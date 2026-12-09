import re
import sys
from pathlib import Path

REFERENCE = Path(__file__).parent / 'skills/lean4/references/official-style-guide.md'

def clean_html_code_blocks(text):
    
    pattern = r'<div class="codehilite">\s*<div class="codehilite">\s*<pre><span></span><code>(.*?)</code></pre>\s*</div>\s*</div>'
    
    def repl(match):
        code = match.group(1)
        code = re.sub(r'<span[^>]*>', '', code)
        code = re.sub(r'</span>', '', code)
        code = code.replace('&lt;', '<').replace('&gt;', '>').replace('&amp;', '&').replace('&quot;', '"')
        return '```lean\n' + code.strip() + '\n```'
        
    cleaned = re.sub(pattern, repl, text, flags=re.DOTALL)
    
    pattern2 = r'<div class="codehilite">\s*<pre><span></span><code>(.*?)</code></pre>\s*</div>'
    cleaned = re.sub(pattern2, repl, cleaned, flags=re.DOTALL)
    
    pattern_pandoc = r'<div class="codehilite">\s*<div class="codehilite">\s*(.*?)\s*</div>\s*</div>'
    def repl_pandoc(match):
        code = match.group(1)
        code = re.sub(r'<[^>]+>', '', code)
        code = re.sub(r'^    ', '', code, flags=re.MULTILINE)
        return '```lean\n' + code.strip() + '\n```'
    
    cleaned = re.sub(pattern_pandoc, repl_pandoc, cleaned, flags=re.DOTALL)
    
    cleaned = re.sub(r'<a[^>]*hover-link[^>]*>#</a>', '', cleaned)
    cleaned = re.sub(r'<span class="kbd">(.*?)</span>', r'`\1`', cleaned)
    
    return cleaned

with open(REFERENCE, 'r') as f:
    text = f.read()

text = clean_html_code_blocks(text)

with open(REFERENCE, 'w') as f:
    f.write(text)

print("Cleaned!")
