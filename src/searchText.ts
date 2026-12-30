export function describeAlternatives(
  names: readonly string[],
  or = "or",
): string {
  if (names.length < 3) {
    return names.join(` ${or} `);
  }
  return `${names.slice(0, -1).join(", ")} ${or} ${names.at(-1)}`;
}

export function describeCurses(
  names: readonly string[],
  or = "or",
  none = "No curses",
): string {
  if (names.length === 0) {
    return none;
  }
  return describeAlternatives(names, or);
}

// The game font is proportional. Measure words using the same font that draws the overlay.
export function wrapSearchText(
  goals: readonly string[],
  width: number,
  measure: (text: string) => number,
): readonly string[] {
  const lines: string[] = [];
  for (const goal of goals) {
    let line = "";
    for (const word of goal.split(" ")) {
      const next = line === "" ? word : `${line} ${word}`;
      if (line !== "" && measure(next) > width) {
        lines.push(line);
        line = word;
      } else {
        line = next;
      }
    }
    if (line !== "") {
      lines.push(line);
    }
  }
  return lines;
}
