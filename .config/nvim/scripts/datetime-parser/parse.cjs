const { createRequire } = require("module");
const path = require("path");

const [, , input, reference, dependencyDir] = process.argv;
const { GB } = createRequire(path.join(dependencyDir, "package.json"))("chrono-node/en");
const text = input.replace(/^(?:(?:on|at|the)\s+)+/i, "");
const [result, extra] = GB.parse(text, new Date(reference));

// Chrono extracts dates from prose. Require one complete expression so a typo
// in the time or timezone does not silently turn into a date-only result.
if (!result || extra || result.end || result.text !== text) {
  console.error("Enter one complete date or time, such as 6 Jan 2027 at 4 pm.");
  process.exit(1);
}

const start = result.start;
const tags = start.tags();
if (tags.has("parser/ENMonthNameParser") && !start.isCertain("day") && !/\b\d{4}\b/.test(text)) {
  console.error("Give a day or a four-digit year after the month name.");
  process.exit(1);
}

const hasDate = ["year", "month", "day", "weekday"].some((field) => start.isCertain(field));
const hasTime = start.isCertain("hour")
  || tags.has("parser/ENCasualTimeParser")
  || tags.has("casualReference/tonight");
const kind = hasTime ? (hasDate ? "datetime" : "time") : "date";
const pad = (number, width = 2) => String(number).padStart(width, "0");
const date = [pad(start.get("year"), 4), pad(start.get("month")), pad(start.get("day"))].join("-");
let instant = date;

if (hasTime) {
  const time = ["hour", "minute", "second"].map((field) => pad(start.get(field))).join(":");
  instant += "T" + time;
  if (start.get("millisecond")) {
    instant += "." + pad(start.get("millisecond"), 3);
  }
  const offset = start.get("timezoneOffset");
  if (offset !== null) {
    const minutes = Math.abs(offset);
    instant += (offset < 0 ? "-" : "+") + pad(Math.floor(minutes / 60)) + ":" + pad(minutes % 60);
  }
}

// Let bttf interpret local wall times, including DST, and format the result.
process.stdout.write(JSON.stringify({ instant, kind }));
