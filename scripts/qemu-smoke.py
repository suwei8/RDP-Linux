#!/usr/bin/env python3
import argparse
import json
import os
import platform
import shutil
import socket
import struct
import subprocess
import sys
import time
import zlib


def read_partition_offset(image):
    with open(image, 'rb') as f:
        f.seek(446)
        entries = f.read(64)
    for index in range(4):
        entry = entries[index * 16:(index + 1) * 16]
        partition_type = entry[4]
        start = struct.unpack_from('<I', entry, 8)[0]
        if partition_type in (0x0B, 0x0C) and start:
            return start * 512
    raise RuntimeError('no FAT configuration partition found in image')


def inject_test_config(image, mcopy, mode):
    offset = read_partition_offset(image)
    directory = os.path.dirname(image)
    config = os.path.join(directory, 'rdplinux-qemu.conf')
    with open(config, 'w', encoding='utf-8') as f:
        f.write(f'''RDPLINUX_MODE={mode}
RDPLINUX_MENU_TIMEOUT=1
WEB_KIOSK_URL=https://k2-lot.hhwpxh.com
RDP_SERVER=127.0.0.1:1
RDP_USERNAME=sw
RDP_CERT_MODE=tofu
RDP_NETWORK_TYPE=auto
RDP_SOUND=1
RDP_CLIPBOARD=1
RDP_DYNAMIC_RESOLUTION=1
RDP_EXTRA_ARGS=
WIFI_SSID=
WIFI_PSK=
RDP_PASSWORD=dummy
''')
    env = dict(os.environ)
    env['MTOOLS_SKIP_CHECK'] = '1'
    subprocess.run(
        [mcopy, '-o', '-i', f'{image}@@{offset}', config, '::rdplinux.conf'],
        check=True,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )


def ppm_to_png(ppm_path, png_path):
    data = open(ppm_path, 'rb').read()
    values = []
    pos = 0
    while len(values) < 4:
        while pos < len(data) and data[pos] in b' \t\r\n':
            pos += 1
        if data[pos:pos + 1] == b'#':
            while pos < len(data) and data[pos:pos + 1] != b'\n':
                pos += 1
            continue
        end = pos
        while end < len(data) and data[end] not in b' \t\r\n':
            end += 1
        values.append(data[pos:end])
        pos = end
    if values[0] != b'P6':
        raise ValueError('unsupported screendump format')
    width = int(values[1])
    height = int(values[2])
    while pos < len(data) and data[pos] in b' \t\r\n':
        pos += 1
    pixels = data[pos:pos + width * height * 3]
    stride = width * 3
    raw = b''.join(b'\x00' + pixels[y * stride:(y + 1) * stride] for y in range(height))

    def chunk(kind, payload):
        return struct.pack('>I', len(payload)) + kind + payload + struct.pack('>I', zlib.crc32(kind + payload) & 0xffffffff)

    png = (b'\x89PNG\r\n\x1a\n'
           + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0))
           + chunk(b'IDAT', zlib.compress(raw, 6))
           + chunk(b'IEND', b''))
    with open(png_path, 'wb') as f:
        f.write(png)


class Qmp:
    def __init__(self, path, timeout=10):
        deadline = time.time() + timeout
        while True:
            try:
                self.sock = socket.socket(socket.AF_UNIX)
                self.sock.connect(path)
                self.sock.settimeout(5)
                break
            except OSError:
                if time.time() >= deadline:
                    raise
                time.sleep(0.2)
        self.file = self.sock.makefile('rb')
        self.receive()
        self.command({'execute': 'qmp_capabilities'})

    def receive(self):
        line = self.file.readline()
        if not line:
            raise RuntimeError('QMP connection closed')
        return json.loads(line.decode('utf-8', 'replace'))

    def command(self, command):
        self.sock.sendall((json.dumps(command) + '\n').encode('utf-8'))
        while True:
            response = self.receive()
            if 'return' in response or 'error' in response:
                return response

    def screendump(self, path):
        return self.command({'execute': 'screendump', 'arguments': {'filename': path}})

    def quit(self):
        return self.command({'execute': 'quit'})


def read_file(path):
    try:
        with open(path, 'r', encoding='utf-8', errors='replace') as f:
            return f.read()
    except FileNotFoundError:
        return ''


def main():
    parser = argparse.ArgumentParser(description='Boot an RDP-Linux disk image in QEMU and validate the kiosk boot chain.')
    parser.add_argument('image')
    parser.add_argument('outdir')
    parser.add_argument('--timeout', type=int, default=180)
    parser.add_argument('--memory', type=int, default=768)
    parser.add_argument('--attach', choices=('usb', 'ide'), default='usb')
    parser.add_argument('--mcopy', default='mcopy')
    parser.add_argument('--mode', choices=('rdp', 'web', 'terminal'), default='rdp')
    parser.add_argument('--no-test-config', action='store_true')
    args = parser.parse_args()

    source = os.path.abspath(args.image)
    outdir = os.path.abspath(args.outdir)
    os.makedirs(outdir, exist_ok=True)
    test_image = os.path.join(outdir, 'test-disk.img')
    try:
        subprocess.run(['cp', '--reflink=auto', '--sparse=always', source, test_image], check=True)
    except (OSError, subprocess.CalledProcessError):
        shutil.copyfile(source, test_image)

    if not args.no_test_config:
        inject_test_config(test_image, args.mcopy, args.mode)

    qmp_path = os.path.join(outdir, 'qmp.sock')
    serial_path = os.path.join(outdir, 'serial.log')
    for path in (qmp_path, serial_path):
        try:
            os.unlink(path)
        except FileNotFoundError:
            pass

    command = [
        'qemu-system-x86_64',
        '-machine', 'pc,accel=kvm:tcg',
        '-cpu', 'qemu64',
        '-smp', '2',
        '-m', str(args.memory),
        '-boot', 'order=c',
        '-usb',
        '-display', 'none',
        '-serial', 'file:' + serial_path,
        '-qmp', 'unix:' + qmp_path + ',server,nowait',
        '-netdev', 'user,id=net0',
        '-device', 'e1000,netdev=net0',
        '-no-reboot',
    ]
    if args.attach == 'usb':
        command += [
            '-drive', f'if=none,id=stick,file={test_image},format=raw,snapshot=on',
            '-device', 'usb-storage,drive=stick',
        ]
    else:
        command += ['-drive', f'file={test_image},format=raw,if=ide,snapshot=on']

    print('starting QEMU:', ' '.join(command), flush=True)
    process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    serial_tail = ''
    exit_code = 1
    qmp = None

    try:
        qmp = Qmp(qmp_path)
        start = time.time()
        last_shot = 0.0
        shot_number = 0
        started_at = None
        fatal_patterns = (
            'No FreeRDP X11 client found',
            'Firefox kiosk browser is not installed',
            'error while loading shared libraries',
            'XPCOMGlueLoad error',
            "Couldn't load XPCOM",
            'xinit: giving up',
            'xinit: unable to connect to X server',
            '(EE) no screens found',
            '(EE) No devices detected',
            'Kernel panic',
        )
        if args.mode == 'web':
            startup_pattern = 'Starting Firefox kiosk browser'
            exit_pattern = 'Browser session exited with status'
            startup_description = 'workstation reached xinit/Firefox startup'
            hold_seconds = 30
        elif args.mode == 'terminal':
            startup_pattern = 'Useful commands:'
            exit_pattern = '__terminal_mode_has_no_exit_marker__'
            startup_description = 'workstation reached terminal mode'
            hold_seconds = 5
        else:
            startup_pattern = 'Starting FreeRDP X11 client'
            exit_pattern = 'RDP session exited with status'
            startup_description = 'kiosk reached xinit/FreeRDP startup'
            hold_seconds = 20

        while time.time() - start < args.timeout:
            elapsed = time.time() - start
            serial = read_file(serial_path)
            serial_tail = serial[-6000:]

            for pattern in fatal_patterns:
                if pattern in serial:
                    print(f'fatal pattern found: {pattern}', flush=True)
                    raise RuntimeError(pattern)

            if startup_pattern in serial and started_at is None:
                started_at = time.time()
                print(startup_description, flush=True)

            if exit_pattern in serial:
                if args.mode == 'rdp' and 'freerdp' in serial.lower():
                    print('xinit exited after FreeRDP executed; no fatal startup pattern detected', flush=True)
                    exit_code = 0
                elif args.mode == 'web':
                    print('browser session exited before the required stability interval', flush=True)
                else:
                    print('xinit exited before any client output was observed', flush=True)
                break

            if started_at is not None and time.time() - started_at >= hold_seconds:
                print(f'{args.mode} startup remained active for {hold_seconds} seconds', flush=True)
                exit_code = 0
                break

            if process.poll() is not None:
                print('QEMU exited before smoke test success', flush=True)
                break

            if elapsed - last_shot >= 10:
                last_shot = elapsed
                shot_number += 1
                ppm = os.path.join(outdir, f'screen-{shot_number:02d}.ppm')
                png = os.path.join(outdir, f'screen-{shot_number:02d}.png')
                qmp.screendump(ppm)
                if os.path.exists(ppm):
                    try:
                        ppm_to_png(ppm, png)
                        os.unlink(ppm)
                    except Exception as exc:
                        print('screenshot conversion failed:', exc, flush=True)
            time.sleep(1)

        if started_at is None and exit_code != 0:
            print(f'did not reach {args.mode} client startup before timeout', flush=True)

    except Exception as exc:
        print('smoke test error:', exc, flush=True)
        exit_code = 1
    finally:
        if process.poll() is None:
            try:
                if qmp is not None:
                    qmp.quit()
                process.wait(timeout=5)
            except Exception:
                process.kill()
                try:
                    process.wait(timeout=5)
                except Exception:
                    pass
        try:
            os.unlink(test_image)
        except OSError:
            pass
        stderr = process.stderr.read().decode('utf-8', 'replace') if process.stderr else ''
        if stderr:
            with open(os.path.join(outdir, 'qemu-stderr.log'), 'w', encoding='utf-8') as f:
                f.write(stderr)
        serial_tail = read_file(serial_path)[-6000:]
        with open(os.path.join(outdir, 'serial-tail.log'), 'w', encoding='utf-8') as f:
            f.write(serial_tail)
        print('serial tail:', flush=True)
        print(serial_tail[-2500:], flush=True)
        print('qemu smoke artifacts:', outdir, flush=True)

    return exit_code


if __name__ == '__main__':
    sys.exit(main())
