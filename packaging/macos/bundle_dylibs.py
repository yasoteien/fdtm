#!/usr/bin/env python3
# This file is part of FDTM (File & Directory Tool for macOS).
# SPDX-FileCopyrightText: 2026 yasoteien
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Puts the libraries FDTM.app needs from outside macOS (Homebrew's
OpenSSL, libjpeg, libpng, giflib, libwebp ...) into the app:
bundle_dylibs.py APP

Every Mach-O file in APP/Contents/MacOS, and every library copied, is read
with otool -L; a library that is not the system's (/usr/lib, /System) is
copied into APP/Contents/Frameworks under its own file name and the
reference is changed with install_name_tool to
@executable_path/../Frameworks/NAME (both programs are in Contents/MacOS),
the copy's own id to the same. @rpath and @loader_path references are found
beside the library that made them. Then each copied library is signed
(ad hoc; the app is signed afterwards by the Makefile). So the app runs on
a Mac without Homebrew (docs/FDTP_MACOS.md). The license files of each
library's package (Homebrew's Cellar/NAME/VERSION: LICENSE*, COPYING*,
NOTICE*, LICENCE*, and a license text named by its SPDX id such as glib's
LGPL-2.1-or-later.txt) go to APP/Contents/Resources/licenses/NAME-VERSION/, as their
licenses ask of a binary copy. Only the standard library and
the Xcode command line tools are used.
"""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

SYSTEM = ('/usr/lib/', '/System/')
# A license file: LICENSE*, LICENCE*, COPYING*, NOTICE*, or the text of a
# license named by its SPDX id (glib keeps only LGPL-2.1-or-later.txt).
LICENSE_NAME = re.compile(r'^(LICEN[CS]E|COPYING|NOTICE)|^(L?GPL|AGPL|MIT|BSD|Apache|MPL|Zlib|ISC|BSL|Unicode)[-A-Za-z0-9.+]*\.(txt|md)$',
                          re.IGNORECASE)


def deps(path):
    out = subprocess.run(['otool', '-L', str(path)], check=True, capture_output=True, text=True).stdout
    lines = out.splitlines()[1:]
    names = [line.strip().split(' (compatibility')[0] for line in lines if line.strip()]
    # A library lists its own id first.
    own = subprocess.run(['otool', '-D', str(path)], capture_output=True, text=True).stdout.splitlines()[1:]
    return [n for n in names if n not in own]


def resolve(name, user):
    """The file a reference names; user is the real path of the file that has it."""
    if name.startswith(('@rpath/', '@loader_path/')):
        found = Path(user).parent / name.split('/', 1)[1]
    else:
        found = Path(name)
    if not found.exists():
        sys.exit(f'bundle_dylibs: {name} (from {user}) not found')
    return found.resolve()


def licenses(real, out):
    """The package's own license files, from the Cellar directory of a library."""
    parts = real.parts
    if 'Cellar' not in parts:
        return None
    i = parts.index('Cellar')
    keg = Path(*parts[:i + 3])
    files = [f for f in keg.iterdir() if f.is_file() and LICENSE_NAME.match(f.name)]
    if not files:
        sys.exit(f'bundle_dylibs: no license file in {keg}')
    dest = out / f'{parts[i + 1]}-{parts[i + 2]}'
    dest.mkdir(parents=True, exist_ok=True)
    for f in files:
        shutil.copyfile(f, dest / f.name)
    return dest.name


def main():
    app = Path(sys.argv[1])
    frameworks = app / 'Contents' / 'Frameworks'
    frameworks.mkdir(parents=True, exist_ok=True)
    todo = [p for p in (app / 'Contents' / 'MacOS').iterdir() if p.is_file()]
    origin = {p: p.resolve() for p in todo}
    copied = {}
    packages = set()
    license_dir = app / 'Contents' / 'Resources' / 'licenses'
    while todo:
        path = todo.pop()
        for name in deps(path):
            if name.startswith(SYSTEM) or name.startswith('@executable_path/'):
                continue
            real = resolve(name, origin[path])
            base = Path(name).name
            target = frameworks / base
            if base not in copied:
                shutil.copyfile(real, target)
                os.chmod(target, 0o644)
                subprocess.run(['install_name_tool', '-id', f'@executable_path/../Frameworks/{base}', str(target)],
                               check=True, capture_output=True)
                copied[base] = target
                origin[target] = real
                package = licenses(real, license_dir)
                if package:
                    packages.add(package)
                todo.append(target)
            subprocess.run(['install_name_tool', '-change', name, f'@executable_path/../Frameworks/{base}', str(path)],
                           check=True, capture_output=True)
    for target in copied.values():
        subprocess.run(['codesign', '--force', '--sign', '-', str(target)], check=True, capture_output=True)
    for path in list(origin):
        left = [n for n in deps(path) if not n.startswith(SYSTEM) and not n.startswith('@executable_path/')]
        if left:
            sys.exit(f'bundle_dylibs: {path} still uses {left}')
    print(f'bundle_dylibs: {len(copied)} libraries in {frameworks}: {" ".join(sorted(copied))}')
    print(f'bundle_dylibs: licenses of {" ".join(sorted(packages))}')


if __name__ == '__main__':
    main()
