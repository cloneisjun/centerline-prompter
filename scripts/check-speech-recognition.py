#!/usr/bin/env python3
"""Feed synthetic speech directly to Centerline; never play it through a speaker."""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--app', type=Path, default=Path.home() / 'Applications/Centerline.app')
parser.add_argument('--language', choices=['ko-KR', 'en-US', 'ja-JP', 'zh-CN'])
parser.add_argument('--rotation', type=float, default=50)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
folder = Path(tempfile.mkdtemp(prefix='centerline-speech-', dir='/tmp'))
voices = {'ko-KR': 'Yuna', 'en-US': 'Samantha', 'ja-JP': 'Kyoko', 'zh-CN': 'Tingting'}
failures = []
print(f'Evidence: {folder}', flush=True)
for language, voice in voices.items():
    if args.language and language != args.language:
        continue
    text = (root / 'Sources/PrompterCore/Resources/Samples' / f'{language}.txt').read_text()
    script = folder / f'{language}.txt'
    audio = folder / f'{language}.aiff'
    script.write_text('\n'.join(text.strip().splitlines()[:3]) + '\n')
    subprocess.run(['say', '-v', voice, '-r', '165', '-o', str(audio), '-f', str(script)], check=True)
    # LaunchServices preserves the installed app's identity for speech authorization.
    # /tmp avoids requesting access to the user's Documents folder.
    subprocess.run(['open', '-n', '-g', '-W', '-a', str(args.app), '--args',
                    '--check-speech-file', language, str(audio), str(script), str(args.rotation)],
                   check=True, timeout=120)
    evidence = script.with_suffix('.txt.jsonl').read_text()
    summary = next((line for line in evidence.splitlines() if line.startswith('RESULT ')), '')
    print(summary or evidence, flush=True)
    if not summary:
        failures.append(language)
        continue
    matched, total = map(int, summary.split('position=')[1].split()[0].split('/'))
    if matched != total:
        failures.append(language)
if failures:
    raise SystemExit(f'Incomplete recognition: {", ".join(failures)}; inspect {folder}')
print('PASS all requested real-time file recognition checks')
