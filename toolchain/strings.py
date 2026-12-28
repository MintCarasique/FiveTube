#!/usr/bin/env python3
"""Checks that every text of the app is translated, and that no translation is left over.
usage: strings.py Sources Resources"""
import glob, json, re, subprocess, sys

sources, resources = sys.argv[1:3]
code = '\n'.join(open(f, encoding='utf-8').read() for f in glob.glob(sources + '/*.m'))
used = set(re.findall(r'FTStr\(@"((?:[^"\\]|\\.)*)"\)', code))
bad = ['not a plain text: ' + c for c in re.findall(r'FTStr\((?!@")[^)]*\)', code)]
bad += ['outside of FTStr: ' + c for c in re.findall(r'"[^"\n]*[\u0400-\u04ff][^"\n]*"', code)]
for lang in ('en', 'ru'):
    path = '%s/%s.lproj/Localizable.strings' % (resources, lang)
    have = json.loads(subprocess.run(['plutil', '-convert', 'json', '-o', '-', path], check=True, capture_output=True).stdout)
    if lang != 'en':
        bad += ['%s has no "%s"' % (lang, k) for k in sorted(used - set(have))]
    bad += ['%s has an unused "%s"' % (lang, k) for k in sorted(set(have) - used)]
    marks = lambda s: re.findall(r'%[@d]', s)
    bad += ['%s changes the placeholders of "%s"' % (lang, k) for k in have if marks(k) != marks(have[k])]
if bad:
    sys.exit('\n'.join('error: ' + b for b in bad))
