# rubocop-slim

A [RuboCop](https://github.com/rubocop/rubocop) plugin for linting and autocorrecting Ruby code embedded in [Slim](https://github.com/slim-template/slim) templates.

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

Add `rubocop-slim` to `plugins` in your `.rubocop.yml`.

```yaml
plugins:
  - rubocop-slim
```

RuboCop now inspects Ruby code embedded in Slim templates. Here is a Rails view in `app/views/posts/index.html.slim`.

```slim
- @posts.each do |post|
  = link_to post.title, post, :class => "title"
```

```console
$ bundle exec rubocop app/views/posts/index.html.slim
Inspecting 1 file
C

Offenses:

app/views/posts/index.html.slim:2:31: C: [Correctable] Style/HashSyntax: Use the new Ruby 1.9 hash syntax.
  = link_to post.title, post, :class => "title"
                              ^^^^^^^^^
app/views/posts/index.html.slim:2:41: C: [Correctable] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
  = link_to post.title, post, :class => "title"
                                        ^^^^^^^

1 file inspected, 2 offenses detected, 2 offenses autocorrectable
```

Run `bundle exec rubocop -a app/views/posts/index.html.slim` to correct both offenses.

```slim
- @posts.each do |post|
  = link_to post.title, post, class: 'title'
```

### Disabling cops

Use Slim comments (`/ ...`) for directives that work with both Slim and Slimi.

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

If you render templates with Slimi 1.0.0, you can also disable a cop in a Ruby comment at the end of an output line.
Only the first line skips `Style/StringLiterals`. Other cops still check both lines.

```slim
= link_to "Home", root_path # rubocop:disable Style/StringLiterals
= link_to "About", about_path
```

Slim 5.2.2 raises a `SyntaxError` when rendering the first line, even though RuboCop accepts it.
For compatibility with Slim, rubocop-slim prevents `--disable-uncorrectable` from adding trailing comments to output lines.

## Related projects

- [rubocop-erb](https://github.com/r7kamura/rubocop-erb)
- [rubocop-haml](https://github.com/r7kamura/rubocop-haml)
