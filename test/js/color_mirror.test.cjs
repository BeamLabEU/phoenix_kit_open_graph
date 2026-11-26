"use strict";

// Unit tests for `mirrorInput` in priv/static/assets/phoenix_kit_og.js — the
// colour picker and its text field showing each other's value
// (`data-pkog-mirror`), which an inline `oninput` used to do.
//
// Run: mix test.js

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const BUNDLE = path.join(__dirname, "../../priv/static/assets/phoenix_kit_og.js");
const { mirrorInput } = require(BUNDLE);

const field = (value, side) => ({
  value,
  getAttribute: (name) => (name === "data-pkog-mirror" && side ? side : null),
});

function pair() {
  const picker = field("#ff0000", "next");
  const text = field("#ff0000", "previous");
  picker.nextElementSibling = text;
  text.previousElementSibling = picker;
  return { picker, text };
}

test("the picker writes its value into the text field after it", () => {
  const { picker, text } = pair();
  picker.value = "#00ff00";
  assert.equal(mirrorInput(picker), text);
  assert.equal(text.value, "#00ff00");
});

test("the text field writes its value into the picker before it", () => {
  const { picker, text } = pair();
  text.value = "#123456";
  assert.equal(mirrorInput(text), picker);
  assert.equal(picker.value, "#123456");
});

test("a field without the attribute, or with no sibling, is left alone", () => {
  const plain = field("x", null);
  plain.nextElementSibling = field("y", null);
  assert.equal(mirrorInput(plain), null);
  assert.equal(plain.nextElementSibling.value, "y");

  assert.equal(mirrorInput(field("x", "next")), null);
  assert.equal(mirrorInput(field("x", "sideways")), null);
  assert.equal(mirrorInput(null), null);
  assert.equal(mirrorInput({}), null);
});

test("the bundle listens for input once, in the capture phase, on the document", () => {
  const listeners = [];
  const document = {
    addEventListener: (type, fn, capture) => listeners.push({ type, fn, capture }),
  };
  const window = { addEventListener() {} };
  const source = fs.readFileSync(BUNDLE, "utf8");
  const run = () => vm.runInNewContext(source, { window, document });

  run();
  run();

  const input = listeners.filter((l) => l.type === "input");
  assert.equal(input.length, 1);
  // Before LiveView's listener on `window`, which serializes the form.
  assert.equal(input[0].capture, true);

  const { picker, text } = pair();
  picker.value = "#abcdef";
  input[0].fn({ target: picker });
  assert.equal(text.value, "#abcdef");
});
