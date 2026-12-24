# rubocop-slim

[![test](https://github.com/r7kamura/rubocop-slim/actions/workflows/test.yml/badge.svg)](https://github.com/r7kamura/rubocop-slim/actions/workflows/test.yml)

[RuboCop](https://github.com/rubocop/rubocop) plugin for [Slim](https://github.com/slim-template/slim) template.

## Installation

Install the gem and add to the application's Gemfile by executing:

```
bundle add rubocop-slim
```

If bundler is not being used to manage dependencies, install the gem by executing:

```
gem install rubocop-slim
```

## Usage

Add `rubocop-slim` to plugins.

```yaml
# .rubocop.yml
plugins:
  - rubocop-slim
```

Now you can use RuboCop also for Slim templates.

```
$ bundle exec rubocop spec/fixtures/dummy.slim
Inspecting 1 file
W

Offenses:

spec/fixtures/dummy.slim:1:3: C: [Correctable] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
- "a"
  ^^^
spec/fixtures/dummy.slim:3:5: C: [Correctable] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
| #{"c"}
    ^^^
spec/fixtures/dummy.slim:5:8: C: [Correctable] Style/ZeroLengthPredicate: Use !empty? instead of size > 0.
- a if array.size > 0
       ^^^^^^^^^^^^^^
spec/fixtures/dummy.slim:6:3: C: [Correctable] Style/NegatedIf: Favor unless over if for negative conditions.
- a if !b
  ^^^^^^^
spec/fixtures/dummy.slim:8:6: W: Lint/LiteralAsCondition: Literal "a" appeared as a condition.
- if "a"
     ^^^
spec/fixtures/dummy.slim:8:6: C: [Correctable] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
- if "a"
     ^^^

1 file inspected, 6 offenses detected, 5 offenses autocorrectable
```

### Disabling cops

Write RuboCop directives in Slim comments (`/ ...`).

For the next statement (RuboCop 1.90 or later):

```slim
/ rubocop:disable-next Style/StringLiterals
= link_to "Home", root_path
```

For a range of lines:

```slim
/ rubocop:disable Style/StringLiterals
= link_to "Home", root_path
= link_to "About", about_path
/ rubocop:enable Style/StringLiterals
```

Do not write them in Ruby comments at the end of output lines. RuboCop accepts them, but Slim raises a syntax error when rendering the template:

```slim
= link_to "Home", root_path # rubocop:disable Style/StringLiterals
```

## Related projects

- https://github.com/r7kamura/rubocop-erb
- https://github.com/r7kamura/rubocop-haml
