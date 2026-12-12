"""Tokyo Night output helpers, ported from the PowerShell profile."""
import re
import sys

COLORS = dict(error='F7768E', warn='E0AF68', ok='9ECE6A', num='FF9E64')
PATTERN = re.compile(r'''(?ix)
(?P<error>\b(error|failed|fatal|exception)\b)|
(?P<warn>\bwarn(?:ing)?\b)|(?P<ok>\b(success|done|ok|passed)\b)|
(?P<num>(?<![\w.:\-/])(?!-?\d{4}-\d{2}-\d{2})(?!-?\d{2}:\d{2}:\d{2})
(?!-?\d+\.\d+\.\d+)(?!-?[0-9a-f]{6,})(?!-?\d{3}(?![\d.]))
(?!-?\d+(?:\.\d+)?%)-?\d+(?:\.\d+)?(?![\w.:%\-/]))''')

def paint(hex_color, text):
    r, g, b = bytes.fromhex(hex_color)
    return f'\033[38;2;{r};{g};{b}m{text}\033[0m'

def highlight(text):
    if '\033' in text:
        return text
    return PATTERN.sub(lambda m: paint(COLORS[m.lastgroup], m.group()), text)

def ollama(line):
    if line.startswith('NAME'):
        return paint('565F89', line.rstrip('\n')) + '\n'
    m = re.match(r'^(\S+)\s+([0-9a-f]+)\s+(\d+(?:\.\d+)?\s+[KMGT]?i?B)\s+(.+)$', line.rstrip('\n'), re.I)
    if not m:
        return line
    return '  '.join(paint(c, v) for c, v in zip(('7DCFFF','2AC3DE','FF9E64','565F89'), m.groups())) + '\n'

if __name__ == '__main__':
    if '--multiline' in sys.argv:
        sys.stdout.write(highlight(sys.stdin.read()))
    else:
        for line in sys.stdin:
            sys.stdout.write(ollama(line) if '--ollama' in sys.argv else highlight(line))
