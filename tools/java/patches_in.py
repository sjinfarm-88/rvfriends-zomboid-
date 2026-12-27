#!/usr/bin/env python3
import hashlib
import os
import subprocess
import sys
import tempfile
import zipfile

from zb_access_check import scan_jar

USAGE = '''patches_in.py check FOLDER...          every jar with patches has a recorded pass (needs no game)
patches_in.py write FOLDER JAR...      has ZombieBuddy put each jar's patches in and records the pass
Settings for write, all paths: CHECK = PatchApplyCheck.java of the coach repository, GAME = projectzomboid.jar,
ZB = ZombieBuddy.jar, VIEWPOINT = Viewpoint.jar, OTHERS = jars of other mods that get patched, JAVA_HOME = a Java 25 kit.'''
RECORD = os.path.join('tools', 'patches-in.txt')
COMMAND = ('CHECK=<coach repository>/tools/PatchApplyCheck.java GAME=<projectzomboid.jar> ZB=<ZombieBuddy.jar> VIEWPOINT=<Viewpoint.jar> '
           'python3 tools/java/patches_in.py write %s %s')
SIGNATURES = ('.SF', '.RSA', '.DSA', '.EC')


def hash_of(path):
    with open(path, 'rb') as jar:
        return hashlib.sha256(jar.read()).hexdigest()


def read_record(root):
    path = os.path.join(root, RECORD)
    if not os.path.exists(path):
        return {}
    with open(path, encoding='utf-8') as lines:
        return {line.split()[0]: line.split()[1:] for line in lines if line.strip()}


def jars_with_patches(root):
    for at, _, names in os.walk(os.path.join(root, 'mods')):
        for name in sorted(names):
            path = os.path.join(at, name)
            if name.endswith('.jar') and scan_jar(path)[0]:
                yield path


def check(roots):
    failed = 0
    for root in roots:
        record = read_record(root)
        for jar in jars_with_patches(root):
            name = os.path.basename(jar)
            jar_hash, result = (record.get(name) or ['', ''])[:2]
            if jar_hash != hash_of(jar):
                print('FAIL  %s has no recorded pass that its patches go in. Run this, then commit %s:' % (name, RECORD))
                print('      ' + COMMAND % (root, os.path.relpath(jar)))
                failed = 1
            elif result == 'not-tried':
                print('note  %s was never tried: %s' % (name, ' '.join(record[name][2:])))
            else:
                print('ok    %s: %s patches seen going in' % (name, result))
    return failed


def without_signatures(jar, folder):
    with zipfile.ZipFile(jar) as signed:
        if not any(n.startswith('META-INF/') and n.endswith(SIGNATURES) for n in signed.namelist()):
            return jar
        bare = os.path.join(folder, 'game.jar')
        with zipfile.ZipFile(bare, 'w') as unsigned:
            for entry in signed.infolist():
                if not (entry.filename.startswith('META-INF/') and entry.filename.endswith(SIGNATURES)):
                    unsigned.writestr(entry, signed.read(entry))
        return bare


def try_jar(jar, folder):
    home = os.environ.get('JAVA_HOME')
    java = os.path.join(home, 'bin', 'java') if home else 'java'
    javac = java + 'c'
    game, others = without_signatures(os.environ['GAME'], folder), [p for p in os.environ.get('OTHERS', '').split(os.pathsep) if p]
    libraries = [game, os.environ['ZB'], os.environ['VIEWPOINT'], *others, jar]
    checker, patched = os.path.join(folder, 'checker'), os.path.join(folder, 'patched-' + os.path.basename(jar))
    subprocess.run([javac, '--release', '21', '-proc:none', '-nowarn', '-cp', os.pathsep.join(libraries), '-d', checker, os.environ['CHECK']], check=True)
    build = subprocess.run([java, '-Djdk.attach.allowAttachSelf=true', '-cp', os.pathsep.join([checker, *libraries]), 'PatchApplyCheck', 'build', jar, patched],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if build.returncode or 'ALL IN (' not in build.stdout:
        return False, build.stdout
    verify = subprocess.run([java, '-cp', os.pathsep.join([checker, patched, *libraries]), 'PatchApplyCheck', 'verify', patched],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return verify.returncode == 0 and 'ALL PASS (' in verify.stdout, verify.stdout


def write(root, jars):
    failed = 0
    record = read_record(root)
    with tempfile.TemporaryDirectory() as folder:
        for jar in jars:
            passed, said = try_jar(jar, folder)
            name = os.path.basename(jar)
            if passed:
                record[name] = [hash_of(jar), str(scan_jar(jar)[0])]
                print('ok    %s: %s patches went in' % (name, record[name][1]))
            else:
                failed = 1
                print('\n'.join(line for line in said.splitlines() if 'FAIL' in line or 'Exception' in line or 'Error' in line)[:3000])
                print('FAIL  %s: nothing recorded' % name)
    with open(os.path.join(root, RECORD), 'w', encoding='utf-8', newline='\n') as lines:
        lines.writelines('%s %s\n' % (name, ' '.join(words)) for name, words in sorted(record.items()))
    return failed


def main(words):
    if len(words) > 1 and words[0] == 'check':
        return check(words[1:])
    if len(words) > 2 and words[0] == 'write':
        return write(words[1], words[2:])
    print(USAGE)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
