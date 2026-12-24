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

- [rubocop-erb](https://github.com/r7kamura/rubocop-erb)
- [rubocop-haml](https://github.com/r7kamura/rubocop-haml)
