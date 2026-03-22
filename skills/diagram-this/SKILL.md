---
name: diagram-this
description: Analyze a conversation transcript and generate an interactive concept map diagram showing the logical flow of ideas, emotions, and connections.
user-invocable: true
---

# Diagram This

When the user says "diagram this" or forwards a conversation/voice message transcript, analyze it and generate an interactive visual concept map.

## How It Works

1. Take the transcript text from the user's message
2. Analyze it to extract key concepts, their relationships, and relevant quotes
3. Generate a self-contained HTML diagram and open it in the browser

## Step-by-Step Instructions

### Step 1: Analyze the Transcript

Generate a JSON analysis with this exact structure. Use they/them pronouns since you don't know the speaker's gender. Focus on making edge labels specific and descriptive — they are the most important part.

```json
{
  "nodes": [
    {
      "id": "1",
      "label": "Short Title",
      "description": "1-2 sentence contextual description using they/them pronouns.",
      "category": "feeling|realization|conflict|reflection|lesson",
      "quotes": ["exact quote from the transcript"]
    }
  ],
  "edges": [
    {
      "source": "1",
      "target": "2",
      "label": "specific descriptive relationship, not generic"
    }
  ]
}
```

Rules for analysis:
- 10-15 nodes maximum
- Categories: "feeling", "realization", "conflict", "reflection", "lesson"
- Edge labels must be specific (e.g. "comfort manufactured false belonging" not "leads to")
- Include 1-2 exact quotes from the transcript per node
- Follow the logical flow of the message from beginning to end
- Use forks where the speaker explores multiple angles

### Step 2: Generate the Diagram HTML

Run the script at `{baseDir}/scripts/generate_diagram.py` with the JSON piped to stdin:

```bash
echo '<YOUR_JSON>' | python3 {baseDir}/scripts/generate_diagram.py
```

The script generates an HTML file at `/tmp/diagram_output.html` and prints its path.

### Step 3: Open the Diagram

Open the generated HTML in the user's default browser:

```bash
open /tmp/diagram_output.html
```

### Step 4: Report Back

Tell the user the diagram is open in their browser. List the key concepts you identified and mention they can:
- **Hover** over nodes to see descriptions
- **Click** nodes to see the exact transcript quotes
- **Drag** nodes to rearrange
- **Scroll** to zoom in/out

## Example Usage

User: "Diagram this: Hey, I wanted to talk about our project timeline..."

You: Analyze the text, run the script, open the browser, and summarize what you found.
