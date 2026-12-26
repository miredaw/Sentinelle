"""Signs a release, so the app can trust it whatever way the panel was reached.

    python tool/sign_update.py windows 1.8.1.21 dist/SentinelleSetup-1.8.1.21.exe https://vault.../t/TOKEN

Prints the three values for the panel's settings page. The signature rides in
the link after a '#': browsers and older apps ignore that part, and it covers
the platform, the version and the file's SHA-256 — so neither can be swapped,
nor an old release passed off as a new one.

The private key never goes into the repository. It is looked for in
SENTINELLE_UPDATE_KEY, then in ../../Sentinelle-Release-Backup/keys. Lose it
and installed apps will not accept updates over plain http any more; its public
half is in lib/services/update_signature.dart.
"""
import base64
import hashlib
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
KEY = os.environ.get('SENTINELLE_UPDATE_KEY') or os.path.normpath(os.path.join(
    HERE, '..', '..', '..', 'Sentinelle-Release-Backup', 'keys', 'update-signing.pem'))


def message(platform, version, sha):
    return f'sentinelle-update-v1\n{platform}\n{version}\n{sha}\n'.encode()


def main():
    if len(sys.argv) != 5 or sys.argv[1] not in ('windows', 'android', 'linux', 'macos'):
        sys.exit(__doc__)
    platform, version, path, url = sys.argv[1:]
    with open(path, 'rb') as f:
        sha = hashlib.file_digest(f, 'sha256').hexdigest()
    sig = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', KEY],
                         input=message(platform, version, sha),
                         stdout=subprocess.PIPE, check=True).stdout
    s = base64.urlsafe_b64encode(sig).decode().rstrip('=')
    print('version', version)
    print('url', url.split('#')[0] + '#s=' + s)
    print('sha256', sha)


main()
