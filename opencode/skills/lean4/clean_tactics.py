import re
import sys
from pathlib import Path

REFERENCE = Path(__file__).parent / 'skills/lean4/references/official-tactics.md'

def clean_html_divs(text):
    text = re.sub(r'<div[^>]*>\n?', '', text)
    text = re.sub(r'</div>\n?', '', text)
    
    text = re.sub(r'<a[^>]*hover-link[^>]*>#</a>', '', text)
    
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text

with open(REFERENCE, 'r') as f:
    text = f.read()

text = clean_html_divs(text)

with open(REFERENCE, 'w') as f:
    f.write(text)

print("Cleaned!")
