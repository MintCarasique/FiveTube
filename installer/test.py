"""A fake device: AFC file service and installation_proxy, written from the protocol and not from Install.m."""
import io, os, plistlib, socket, struct, subprocess, sys, tempfile, threading, zipfile

def read(s, n):
    b = b''
    while len(b) < n:
        d = s.recv(n - len(b))
        if not d: raise EOFError
        b += d
    return b

class Device:
    def __init__(self, replies, full=False, cut=None):
        self.files, self.replies, self.full, self.cut, self.command, self.dirs = {}, replies, full, cut, None, []
        self.ports = [self.listen(self.afc), self.listen(self.proxy)]
    def listen(self, serve):
        l = socket.create_server(('127.0.0.1', 0))
        def run():
            s, _ = l.accept()
            try: serve(s)
            except (EOFError, ConnectionError): pass
            s.close()
        threading.Thread(target=run, daemon=True).start()
        return l.getsockname()[1]
    def afc(self, s):
        names, count, written = {}, 0, 0
        while True:
            magic, total, this, number, op = struct.unpack('<8sQQQQ', read(s, 40))
            assert magic == b'CFA6LPAA' and number == count and 40 <= this <= total, 'bad header'
            count += 1
            args, payload = read(s, this - 40), read(s, total - this)
            code, out = 1, struct.pack('<Q', 0)
            if op == 9: self.dirs.append(args.rstrip(b'\0').decode())
            elif op == 13:
                assert struct.unpack('<Q', args[:8])[0] == 3 and args.endswith(b'\0')
                names[7] = args[8:-1].decode(); self.files[names[7]] = b''
                code, out = 14, struct.pack('<Q', 7)
            elif op == 16:
                if self.full: out = struct.pack('<Q', 18)
                else: self.files[names[struct.unpack('<Q', args)[0]]] += payload
                written += len(payload)
                if self.cut and written > self.cut: return
            elif op == 20: names.pop(struct.unpack('<Q', args)[0])
            else: raise AssertionError(op)
            reply = struct.pack('<8sQQQQ', magic, 48, 48, number, code) + out
            s.sendall(reply[:5]); s.sendall(reply[5:])      # answers may arrive in pieces
    def proxy(self, s):
        self.command = plistlib.loads(read(s, struct.unpack('>I', read(s, 4))[0]))
        for r in self.replies:
            d = plistlib.dumps(r)
            s.sendall(struct.pack('>I', len(d)) + d)

def ipa(path, info=None, extra=(), payload='Payload/Тест [1].app/'):
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr(payload + 'Info.plist', plistlib.dumps({'CFBundleIdentifier': 'a.b', 'CFBundleName': 'T', 'MinimumOSVersion': '5.0', 'UIDeviceFamily': [2], **(info or {})}, fmt=plistlib.FMT_BINARY))
        z.writestr(payload + 'Frameworks/X.app/Info.plist', 'nested, must be ignored')
        z.writestr(payload + 'data', os.urandom(300_000))
        for n, d in extra: z.writestr(n, d)
    return path

done = [{'Status': 'CreatingStagingDirectory', 'PercentComplete': 5}, {'Status': 'VerifyingApplication', 'PercentComplete': 40}, {'Status': 'Complete'}]
def run(file, device, *target):
    r = subprocess.run([sys.argv[1], file, *map(str, device.ports), *target], capture_output=True, text=True, timeout=30)
    return r.returncode, r.stdout
def check(name, ok, got=''):
    print('ok  ' if ok else 'FAIL', name, '' if ok else got)
    global failed; failed |= not ok
failed = False
with tempfile.TemporaryDirectory() as t:
    f = ipa(t + "/it's a file.ipa")
    d = Device(done); r = run(f, d, '5.1.1', 'iPad1,1')
    check('installs', r == (0, 'OK'), r)
    check('file arrives intact', d.files == {'PublicStaging/a.b.ipa': open(f, 'rb').read()} and d.dirs == ['PublicStaging'])
    check('install command', d.command == {'Command': 'Install', 'PackagePath': 'PublicStaging/a.b.ipa', 'ClientOptions': {'CFBundleIdentifier': 'a.b'}}, d.command)
    g = ipa(t + '/store.ipa', extra=[('Payload/Тест [1].app/SC_Info/T.sinf', b'sinf'), ('iTunesMetadata.plist', b'meta')])
    d = Device(done); r = run(g, d)
    check('App Store files are passed on', d.command and d.command['ClientOptions'] == {'CFBundleIdentifier': 'a.b', 'ApplicationSINF': b'sinf', 'iTunesMetadata': b'meta'}, d.command)
    r = run(f, Device([{'Error': 'ApplicationVerificationFailed'}])); check('signature refused', r[0] == 1 and 'AppSync' in r[1], r)
    r = run(f, Device([{'Error': 'Strange', 'ErrorDescription': 'why'}])); check('unknown error is shown', r[0] == 1 and 'Strange: why' in r[1], r)
    r = run(f, Device(done, full=True)); check('disk full', r[0] == 1 and 'места' in r[1], r)
    r = run(f, Device(done, cut=100_000)); check('cable pulled while copying', r[0] == 1 and 'копировании' in r[1], r)
    r = run(f, Device(done[:1])); check('cable pulled while installing', r[0] == 1 and 'установки' in r[1], r)
    r = run(f, Device(done), '4.3', 'iPad1,1'); check('old iOS refused', r[0] == 1 and 'требует iOS 5.0' in r[1], r)
    r = run(f, Device(done), '5', 'iPad1,1'); check('5 is 5.0', r[0] == 0, r)
    r = run(f, Device(done), '6.0', 'iPhone3,1'); check('iPad app refused on iPhone', r[0] == 1 and 'только на iPad' in r[1], r)
    open(t + '/bad.ipa', 'wb').write(b'not a zip'); r = run(t + '/bad.ipa', Device(done)); check('broken file', r[0] == 1 and 'прочитать' in r[1], r)
    with zipfile.ZipFile(t + '/none.ipa', 'w') as z: z.writestr('x', 'y')
    r = run(t + '/none.ipa', Device(done)); check('no app inside', r[0] == 1 and 'нет приложения' in r[1], r)
    open(t + '/cut.ipa', 'wb').write(open(f, 'rb').read()[:200_000]); r = run(t + '/cut.ipa', Device(done)); check('half a file', r[0] == 1 and 'прочитать' in r[1], r)
    own = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../build/FiveTube.ipa')
    if os.path.exists(own):
        d = Device(done); r = run(own, d, '5.1.1', 'iPad1,1'); check('FiveTube.ipa', r == (0, 'OK') and list(d.files.values()) == [open(own, 'rb').read()], r)
sys.exit(failed)
