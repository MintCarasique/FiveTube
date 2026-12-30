#!/usr/bin/env python3
"""Packs an .app into a .deb for a jailbroken iPad. usage: deb.py App.app out.deb version icons

Files in the folder `icons` replace those of the same name in the app."""
import io, os, sys, tarfile, time

app, out, version, icons = sys.argv[1:5]
name = os.path.basename(app)


def tar(fill):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode='w:gz', format=tarfile.GNU_FORMAT) as t:
        fill(t)
    return b.getvalue()


def add(t, arc, data=None, mode=0o755):
    i = tarfile.TarInfo(arc)
    i.mode, i.mtime, i.uname, i.gname = mode, int(time.time()), 'root', 'wheel'
    if data is None:
        i.type = tarfile.DIRTYPE
        t.addfile(i)
    else:
        i.size = len(data)
        t.addfile(i, io.BytesIO(data))


def data(t):
    for d in ('./', './Applications/'):
        add(t, d)
    for root, _, files in os.walk(app):
        rel = os.path.relpath(root, app)
        base = './Applications/' + name + ('' if rel == '.' else '/' + rel)
        add(t, base + '/')
        for f in sorted(files):
            p = os.path.join(root, f)
            if rel == '.' and os.path.exists(os.path.join(icons, f)):
                p = os.path.join(icons, f)
            mode = 0o755 if os.access(p, os.X_OK) else 0o644
            if rel == '.' and f == 'update':
                mode = 0o4755           # runs as root: Updater/update.m
            add(t, base + '/' + f, open(p, 'rb').read(), mode)


control = f'''Package: app.fivetube
Name: FiveTube
Version: {version}
Architecture: iphoneos-arm
Section: Multimedia
Depends: firmware (>= 5.0)
Maintainer: FiveTube
Description: Video client for iPad 1 and iOS 5
'''
refresh = b'#!/bin/sh\nsu mobile -c uicache 2>/dev/null || uicache\nexit 0\n'


def ctl(t):
    add(t, './')
    add(t, './control', control.encode(), 0o644)
    add(t, './postinst', refresh)
    add(t, './postrm', refresh)


with open(out, 'wb') as f:
    f.write(b'!<arch>\n')
    for n, b in (('debian-binary', b'2.0\n'), ('control.tar.gz', tar(ctl)), ('data.tar.gz', tar(data))):
        f.write(f'{n:<16}{int(time.time()):<12}{0:<6}{0:<6}{"100644":<8}{len(b):<10}`\n'.encode() + b + (b'\n' if len(b) % 2 else b''))
print('wrote', out)
