#!/usr/bin/env python3
"""Generate a self-contained HTML diagram from JSON analysis on stdin."""

import json
import sys
import urllib.request

CYTOSCAPE_CDN = "https://cdnjs.cloudflare.com/ajax/libs/cytoscape/3.30.4/cytoscape.min.js"
CYTOSCAPE_LOCAL = "/tmp/cytoscape.min.js"
OUTPUT_PATH = "/tmp/diagram_output.html"


def get_cytoscape_js():
    """Get cytoscape.js source — use cached local copy or download."""
    import os
    if os.path.exists(CYTOSCAPE_LOCAL):
        with open(CYTOSCAPE_LOCAL) as f:
            return f.read()
    try:
        with urllib.request.urlopen(CYTOSCAPE_CDN, timeout=10) as resp:
            js = resp.read().decode()
        with open(CYTOSCAPE_LOCAL, "w") as f:
            f.write(js)
        return js
    except Exception:
        sys.exit("Error: Could not load cytoscape.js")


def generate_html(data_json, cytoscape_js):
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Conversation Diagram</title>
<style>
* {{ margin:0; padding:0; box-sizing:border-box; }}
body {{ font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif; background:#f8f9fa; }}
#cy {{ width:100vw; height:100vh; }}
#tooltip {{ display:none; position:fixed; background:white; border-radius:12px; padding:16px 20px; max-width:360px; box-shadow:0 8px 30px rgba(0,0,0,0.15); z-index:1000; font-size:13px; line-height:1.6; pointer-events:none; border-left:4px solid #999; }}
#tooltip .t-title {{ font-weight:700; font-size:15px; margin-bottom:6px; }}
#tooltip .t-desc {{ color:#555; margin-bottom:8px; }}
#tooltip .t-cat {{ display:inline-block; font-size:9px; font-weight:600; text-transform:uppercase; letter-spacing:0.8px; padding:3px 8px; border-radius:4px; }}
#quote-panel {{ position:fixed; top:0; right:0; width:380px; height:100%; background:white; border-left:1px solid #e5e7eb; box-shadow:-4px 0 20px rgba(0,0,0,0.06); z-index:60; transform:translateX(100%); transition:transform 0.25s ease; display:flex; flex-direction:column; }}
#quote-panel.open {{ transform:translateX(0); }}
#quote-panel .qp-header {{ padding:16px 20px; border-bottom:1px solid #e5e7eb; display:flex; justify-content:space-between; align-items:center; }}
#quote-panel .qp-title {{ font-weight:700; font-size:15px; }}
#quote-panel .qp-close {{ cursor:pointer; font-size:18px; color:#6b7280; background:none; border:none; padding:4px 8px; border-radius:4px; }}
#quote-panel .qp-close:hover {{ background:#f3f4f6; }}
#quote-panel .qp-desc {{ padding:16px 20px; font-size:13px; color:#6b7280; line-height:1.6; border-bottom:1px solid #e5e7eb; }}
#quote-panel .qp-quotes {{ flex:1; overflow-y:auto; padding:16px 20px; }}
.quote-block {{ background:#FFFBEB; border-left:3px solid #F59E0B; padding:12px 16px; border-radius:0 8px 8px 0; margin-bottom:12px; font-size:13px; line-height:1.6; color:#92400E; font-style:italic; }}
.quote-label {{ font-size:11px; font-weight:600; text-transform:uppercase; letter-spacing:0.5px; color:#6b7280; margin-bottom:8px; }}
#legend {{ position:fixed; bottom:12px; left:12px; background:white; border-radius:8px; padding:10px 14px; box-shadow:0 2px 8px rgba(0,0,0,0.06); display:flex; gap:12px; font-size:10px; z-index:40; }}
#legend span {{ display:flex; align-items:center; gap:4px; color:#888; }}
#legend .dot {{ width:10px; height:10px; border-radius:3px; border:1.5px solid; }}
</style>
</head>
<body>
<div id="cy"></div>
<div id="tooltip"><div class="t-title"></div><div class="t-desc"></div><div class="t-cat"></div></div>
<div id="quote-panel">
    <div class="qp-header"><span class="qp-title" id="qp-title"></span><button class="qp-close" onclick="document.getElementById('quote-panel').classList.remove('open')">&times;</button></div>
    <div class="qp-desc" id="qp-desc"></div>
    <div class="qp-quotes"><div class="quote-label">From the transcript</div><div id="qp-quotes-list"></div></div>
</div>
<div id="legend">
    <span><div class="dot" style="background:#DBEAFE;border-color:#3B82F6"></div>Feeling</span>
    <span><div class="dot" style="background:#FEF3C7;border-color:#F59E0B"></div>Realization</span>
    <span><div class="dot" style="background:#FEE2E2;border-color:#EF4444"></div>Conflict</span>
    <span><div class="dot" style="background:#D1FAE5;border-color:#10B981"></div>Reflection</span>
    <span><div class="dot" style="background:#EDE9FE;border-color:#8B5CF6"></div>Lesson</span>
</div>
<script>{cytoscape_js}</script>
<script>
var colors = {{
    feeling:     {{ bg:'#DBEAFE', border:'#3B82F6', text:'#1E40AF' }},
    realization: {{ bg:'#FEF3C7', border:'#F59E0B', text:'#92400E' }},
    conflict:    {{ bg:'#FEE2E2', border:'#EF4444', text:'#991B1B' }},
    reflection:  {{ bg:'#D1FAE5', border:'#10B981', text:'#065F46' }},
    lesson:      {{ bg:'#EDE9FE', border:'#8B5CF6', text:'#5B21B6' }}
}};

var data = {data_json};

var primaryIds = {{}};
if (data.nodes.length > 0) {{ primaryIds[data.nodes[0].id] = true; primaryIds[data.nodes[data.nodes.length-1].id] = true; }}
var outCount = {{}};
data.edges.forEach(function(e) {{ outCount[e.source] = (outCount[e.source]||0)+1; }});
Object.keys(outCount).forEach(function(id) {{ if (outCount[id]>=2) primaryIds[id]=true; }});

var elements = [];
data.nodes.forEach(function(n) {{
    var c = colors[n.category] || colors.reflection;
    var tier = primaryIds[n.id] ? 'primary' : 'secondary';
    elements.push({{ data: {{ id:n.id, label:n.label, description:n.description, category:n.category, quotes:JSON.stringify(n.quotes||[]), bgColor:c.bg, borderColor:c.border, textColor:c.text, tier:tier }} }});
}});
data.edges.forEach(function(e) {{
    elements.push({{ data: {{ id:e.source+'-'+e.target, source:e.source, target:e.target, label:e.label }} }});
}});

var cy = cytoscape({{
    container: document.getElementById('cy'),
    elements: elements,
    style: [
        {{ selector:'node[tier="primary"]', style: {{
            'label':'data(label)', 'text-wrap':'wrap', 'text-max-width':'120px',
            'font-size':'11px', 'font-weight':'700', 'color':'data(textColor)',
            'text-valign':'center', 'text-halign':'center',
            'background-color':'data(bgColor)', 'border-width':2.5, 'border-color':'data(borderColor)',
            'shape':'roundrectangle', 'width':'label', 'height':'label', 'padding':'14px'
        }} }},
        {{ selector:'node[tier="secondary"]', style: {{
            'label':'data(label)', 'text-wrap':'wrap', 'text-max-width':'100px',
            'font-size':'10px', 'font-weight':'600', 'color':'data(textColor)',
            'text-valign':'center', 'text-halign':'center',
            'background-color':'data(bgColor)', 'border-width':1.5, 'border-color':'data(borderColor)',
            'shape':'roundrectangle', 'width':'label', 'height':'label', 'padding':'10px'
        }} }},
        {{ selector:'node:selected', style: {{ 'border-width':3, 'border-color':'#1D4ED8' }} }},
        {{ selector:'edge', style: {{
            'label':'data(label)', 'font-size':'8px', 'font-style':'italic', 'color':'#666',
            'text-wrap':'wrap', 'text-max-width':'120px', 'text-rotation':'0',
            'text-margin-y':-10,
            'text-background-color':'#f8f9fa', 'text-background-opacity':0.95,
            'text-background-padding':'3px', 'text-background-shape':'roundrectangle',
            'width':2, 'line-color':'#D1D5DB',
            'target-arrow-color':'#9CA3AF', 'target-arrow-shape':'triangle',
            'curve-style':'taxi', 'taxi-direction':'downward', 'taxi-turn':'50px',
            'arrow-scale':1.4, 'line-opacity':0.7
        }} }}
    ],
    layout: {{ name:'breadthfirst', directed:true, spacingFactor:0.85, padding:20, avoidOverlap:true, maximal:true }},
    minZoom:0.3, maxZoom:3, wheelSensitivity:0.3
}});

cy.on('layoutstop', function() {{ cy.fit(null,25); }});

var tooltip = document.getElementById('tooltip');
cy.on('mouseover','node',function(evt) {{
    var n=evt.target, c=colors[n.data('category')]||colors.reflection;
    tooltip.style.borderLeftColor=c.border;
    tooltip.querySelector('.t-title').textContent=n.data('label');
    tooltip.querySelector('.t-title').style.color=c.text;
    tooltip.querySelector('.t-desc').textContent=n.data('description');
    var cat=tooltip.querySelector('.t-cat'); cat.textContent=n.data('category'); cat.style.background=c.bg; cat.style.color=c.text;
    tooltip.style.display='block';
}});
cy.on('mousemove','node',function(evt) {{
    var x=evt.originalEvent.clientX, y=evt.originalEvent.clientY;
    if(x+370>window.innerWidth) x=x-370; else x=x+15;
    if(y+150>window.innerHeight) y=y-150; else y=y+15;
    tooltip.style.left=x+'px'; tooltip.style.top=y+'px';
}});
cy.on('mouseout','node',function() {{ tooltip.style.display='none'; }});

cy.on('tap','node',function(evt) {{
    var n=evt.target, c=colors[n.data('category')]||colors.reflection;
    var panel=document.getElementById('quote-panel');
    document.getElementById('qp-title').textContent=n.data('label');
    document.getElementById('qp-title').style.color=c.text;
    document.getElementById('qp-desc').textContent=n.data('description');
    var quotes=[]; try {{ quotes=JSON.parse(n.data('quotes')); }} catch(e) {{}}
    var list=document.getElementById('qp-quotes-list'); list.innerHTML='';
    if(quotes.length>0) {{ quotes.forEach(function(q) {{
        var d=document.createElement('div'); d.className='quote-block'; d.textContent='\\u201c'+q+'\\u201d'; list.appendChild(d);
    }}); }} else {{
        var d=document.createElement('div'); d.style.cssText='color:#999;font-size:13px;font-style:italic';
        d.textContent='No direct quotes for this concept.'; list.appendChild(d);
    }}
    panel.classList.add('open');
}});
</script>
</body>
</html>"""


if __name__ == "__main__":
    raw = sys.stdin.read().strip()
    # Extract JSON if wrapped in markdown fences
    if "```" in raw:
        lines = raw.split("\n")
        in_block = False
        json_lines = []
        for line in lines:
            if line.strip().startswith("```"):
                in_block = not in_block
                continue
            if in_block:
                json_lines.append(line)
        raw = "\n".join(json_lines)

    start = raw.find("{")
    end = raw.rfind("}") + 1
    if start >= 0 and end > start:
        raw = raw[start:end]

    data = json.loads(raw)
    cytoscape_js = get_cytoscape_js()
    html = generate_html(json.dumps(data), cytoscape_js)

    with open(OUTPUT_PATH, "w") as f:
        f.write(html)

    print(OUTPUT_PATH)
