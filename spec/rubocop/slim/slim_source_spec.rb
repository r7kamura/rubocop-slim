# frozen_string_literal: true

require 'open3'
require 'slim'
require 'tmpdir'

RSpec.describe RuboCop::Slim::SlimSource do
  let(:directory) do
    Dir.mktmpdir
  end

  before do
    File.write("#{directory}/.rubocop.yml", <<~YAML)
      plugins:
        - rubocop-slim
      AllCops:
        NewCops: enable
        SuggestExtensions: false
        TargetRubyVersion: 3.3
    YAML
  end

  after do
    FileUtils.remove_entry(directory)
  end

  def autocorrect(
    template,
    *
  )
    inspect_template(template, '-A', *)
    File.binread("#{directory}/dummy.slim").force_encoding(Encoding::UTF_8)
  end

  # @return [Array<String>] Lines, columns and names of offenses.
  def inspect_template(
    template,
    *options
  )
    File.binwrite("#{directory}/dummy.slim", template)
    output, = Open3.capture2e(
      'rubocop',
      '--cache',
      'false',
      '--format',
      'emacs',
      *options,
      'dummy.slim',
      chdir: directory
    )
    output.scan(%r{slim:(\d+:\d+): \w: (?:\[[\w ]+\] )?([\w/]+):}).map { |values| values.join(' ') }
  end

  it 'only corrects quotes that cannot become Slim whitespace markers' do
    template = <<~SLIM
      span ="("
      span =")"
      = "hi"
    SLIM
    expect(autocorrect(template, '--only', 'Style/StringLiterals')).to eq(<<~SLIM)
      span ="("
      span =")"
      = 'hi'
    SLIM
  end

  it 'preserves quotes next to tag whitespace markers while correcting standalone output' do
    template = <<~SLIM
      span =<"hi"
      span =>"hi"
      span ==<>"hi"
      ="hi"
      div
        =<"hi"
    SLIM
    corrected = autocorrect(template, '--only', 'Style/StringLiterals')
    expect(corrected).to eq(<<~SLIM)
      span =<"hi"
      span =>"hi"
      span ==<>"hi"
      ='hi'
      div
        =<'hi'
    SLIM
    expect(Slim::Template.new { corrected }.render).to eq(Slim::Template.new { template }.render)
  end

  it 'preserves dynamic tag continuations when a custom exclusion enables the cop' do
    File.open("#{directory}/.rubocop.yml", 'a') do |file|
      file.write(<<~YAML)
        Style/RedundantLineContinuation:
          Exclude: [skip.slim]
      YAML
    end
    template = <<~'SLIM'
      *{ \
        tag: 'div' \
      }
    SLIM
    cop = 'Style/RedundantLineContinuation'
    expect(inspect_template(template, '--only', cop)).not_to be_empty
    corrected = autocorrect(template, '--only', cop)
    expect(corrected).to eq(template)
    expect(Slim::Template.new { corrected }.render).to eq('<div></div>')
  end

  it 'reports a conditional without splitting an attribute across lines' do
    template = "p class=(ok ? 'x' : 'y' if flag)\n"
    expect(inspect_template(template, '--only', 'Style/IfUnlessModifierOfIfUnless')).to eq(
      ['1:25 Style/IfUnlessModifierOfIfUnless']
    )
    expect(autocorrect(template, '--only', 'Style/IfUnlessModifierOfIfUnless')).to eq(template)
  end

  it 'preserves Slim continuations without conflicting array spacing corrections' do
    template = <<~'SLIM'
      *{ \
        tag: 'div' \
      }
      = foo([\
        1, 2]\
      )
    SLIM
    cops = 'Layout/LineContinuationSpacing,Layout/SpaceInsideArrayLiteralBrackets,Style/RedundantLineContinuation'
    expect(inspect_template(template, '--only', cops)).to be_empty
    expect(autocorrect(template, '--only', cops)).to eq(template)
  end

  it 'reports duplicate definitions and only corrects spaces before real semicolons' do
    template = <<~SLIM
      - foo ; bar
      ruby:
        def foo; end
        def foo; end
    SLIM
    cops = 'Layout/SpaceBeforeSemicolon,Lint/DuplicateMethods'
    expect(inspect_template(template, '--only', cops)).to eq(
      ['1:6 Layout/SpaceBeforeSemicolon', '4:3 Lint/DuplicateMethods']
    )
    expect(autocorrect(template, '--only', cops)).to eq(template.sub('foo ;', 'foo;'))
  end

  it 'reports offenses at their positions in the template' do
    expect(
      inspect_template(<<~SLIM)
        - if a
          p = "日本語"
        - else
          = foo(:b => 1)
        = "c"
      SLIM
    ).to eq(
      [
        '2:7 Style/StringLiterals',
        '4:9 Style/HashSyntax',
        '5:3 Style/StringLiterals'
      ]
    )
  end

  it 'preserves a heredoc terminator at the end of a ruby: filter' do
    template = <<~SLIM
      ruby:
        x = <<~X
          a
        X
    SLIM

    expect(inspect_template(template, '--only', 'Lint/Syntax')).to be_empty
  end

  it 'closes a conditional after a heredoc on a separate line' do
    template = <<~SLIM
      - if ok
        ruby:
          x = <<~X
            a
          X
    SLIM

    expect(inspect_template(template, '--only', 'Lint/Syntax')).to be_empty
  end

  it 'closes a conditional after a comment following a multiline string' do
    template = <<~SLIM
      - if ok
        ruby:
          title = 'first
          last' # café
    SLIM

    expect(inspect_template(template, '--only', 'Lint/Syntax')).to be_empty
  end

  it 'recognizes a trailing comment on a comma continuation' do
    template = <<~SLIM
      - if ok
        - title = 'first,
          last' # note
    SLIM

    expect(inspect_template(template, '--only', 'Lint/Syntax')).to be_empty
  end

  it 'separates a continued ruby: line from the following expression' do
    template = <<~'SLIM'
      ruby:
        puts \
      = 1+2
    SLIM

    expect(inspect_template(template, '--only', 'Layout/SpaceAroundOperators')).to eq(
      ['3:4 Layout/SpaceAroundOperators']
    )
  end

  it 'terminates a continued ruby: line at the end of the template' do
    template = <<~'SLIM'
      ruby:
        puts \
    SLIM

    expect(inspect_template(template.chomp, '--only', 'Lint/Syntax')).to be_empty
  end

  it 'reports offenses in inline Ruby at their template positions' do
    expect(inspect_template("ruby: x=1\n")).to eq(['1:7 Lint/UselessAssignment', '1:8 Layout/SpaceAroundOperators'])
  end

  it 'preserves the prefix and indentation when correcting inline Ruby' do
    expect(autocorrect("div\n  ruby: x=1\n  = x\n")).to eq("div\n  ruby: x = 1\n  = x\n")
  end

  context 'when correcting multiline keys with Prism' do
    before do
      File.open("#{directory}/.rubocop.yml", 'a') { |file| file.puts '  ParserEngine: parser_prism' }
    end

    def correct_key(template)
      inspect_template(template, '-a', '--only', 'Lint/SymbolConversion')
      File.read("#{directory}/dummy.slim")
    end

    it 'removes the filter indentation from the corrected key' do
      template = <<~SLIM
        ruby:
          h = { 'a
          b': 1 }
        = h.keys.first.to_s
      SLIM

      corrected = correct_key(template)
      expect(corrected).to eq(template.sub("'a\n  b'") { '"a\nb"' })
      expect(Slim::Template.new { corrected }.render).to eq("a\nb")
    end

    it 'preserves the extra indentation of a tab after an inline comment' do
      template = <<~SLIM
        ruby: # comment
          h = { 'a
        \tb': 1 }
        = h.keys.first.to_s
      SLIM

      corrected = correct_key(template)
      expect(corrected).to eq(template.sub("'a\n\tb'") { '"a\n  b"' })
      expect(Slim::Template.new { corrected }.render).to eq(Slim::Template.new { template }.render)
    end
  end

  it 'maps offenses after the indentation of a nested multiline key' do
    template = <<~SLIM
      div
        ruby:
          h = { 'a
            b': 1+2 }
        = h.keys.first.to_s
    SLIM

    expect(inspect_template(template, '-a', '--only', 'Layout/SpaceAroundOperators')).to eq(
      ['4:12 Layout/SpaceAroundOperators']
    )
    expect(File.read("#{directory}/dummy.slim")).to eq(template.sub('1+2', '1 + 2'))
  end

  it 'extracts only the extra indentation in multiline literals' do
    template = <<~SLIM
      ruby:
        pattern = /a
          b/
        text = %q(a
      \tb)
    SLIM

    source = described_class.new(RuboCop::ProcessedSource.new(template, 3.3, 'dummy.slim'))
    expect(source.raw_source).to include(<<~RUBY.chomp)
      pattern = /a
        b/
        text = %q(a
        b)
    RUBY
  end

  it 'reports syntax errors in inline Ruby' do
    expect(inspect_template("ruby: x = )\n")).to eq(['1:11 Lint/Syntax'])
  end

  it 'preserves literal text when the closing brace is on another line' do
    template = <<~'SLIM'
      p #{1+2
        }
    SLIM
    expect(autocorrect(template, '--only', 'Layout/SpaceAroundOperators')).to eq(template)
  end

  it 'corrects complete interpolations inside multiline text' do
    template = <<~'SLIM'
      p #{1+2
        日#{2+3} \#{3+4} #{{4+5}}}
    SLIM
    expect(autocorrect(template, '--only', 'Layout/SpaceAroundOperators')).to eq(<<~'SLIM')
      p #{1+2
        日#{2 + 3} \#{3+4} #{{4 + 5}}}
    SLIM
  end

  it 'corrects multiline interpolations in quoted attributes' do
    template = <<~'SLIM'
      p title="#{1+2
        }"
    SLIM
    expect(autocorrect(template, '--only', 'Layout/SpaceAroundOperators')).to eq(<<~'SLIM')
      p title="#{1 + 2
        }"
    SLIM
  end

  it 'preserves the BOM and multibyte text when correcting interpolations' do
    template = "\uFEFFp 日本語 \#{\"foo\"} 後 \#{\"bar\"}\n"
    expect(inspect_template(template)).to eq(['1:10 Style/StringLiterals', '1:21 Style/StringLiterals'])
    expect(autocorrect(template)).to eq("\uFEFFp 日本語 \#{'foo'} 後 \#{'bar'}\n")
  end

  it 'reports offenses about the relation of codes' do
    expect(
      inspect_template(<<~SLIM)
        - used = 1
        - unused = 2
        - if !a
          = used
      SLIM
    ).to eq(
      [
        '2:3 Lint/UselessAssignment',
        '3:3 Style/NegatedIf'
      ]
    )
  end

  it 'disables only the named cop on the output line and preserves the directive during autocorrection' do
    template = <<~SLIM
      = link_to "Home",root_path # rubocop:disable Style/StringLiterals
      = link_to "About", about_path
    SLIM
    expect(inspect_template(template, '--only', 'Layout/SpaceAfterComma,Style/StringLiterals')).to eq(
      [
        '1:17 Layout/SpaceAfterComma',
        '2:11 Style/StringLiterals'
      ]
    )
    expect(autocorrect(template)).to eq(<<~SLIM)
      = link_to "Home", root_path # rubocop:disable Style/StringLiterals
      = link_to 'About', about_path
    SLIM
  end

  it 'treats a directive inside an output string as text' do
    expect(
      inspect_template(<<~SLIM, '--only', 'Style/StringLiterals')
        = "Home # rubocop:disable Style/StringLiterals"
      SLIM
    ).to eq(['1:3 Style/StringLiterals'])
  end

  it 'keeps the body of an output block enabled' do
    expect(
      inspect_template(<<~SLIM, '--only', 'Style/StringLiterals')
        = wrapper("Home") do # rubocop:disable Style/StringLiterals
          = "About"
      SLIM
    ).to eq(['2:5 Style/StringLiterals'])
  end

  it 'respects directives in Ruby comments' do
    expect(
      inspect_template(<<~SLIM)
        = "a" # rubocop:disable Style/StringLiterals
        = "b"
        - # rubocop:disable Style/StringLiterals
        = "c"
        = "d"
        - # rubocop:enable Style/StringLiterals
        = "e"
      SLIM
    ).to eq(
      [
        '2:3 Style/StringLiterals',
        '7:3 Style/StringLiterals'
      ]
    )
  end

  it 'respects directives in Slim comments' do
    expect(
      inspect_template(<<~SLIM, '--only', 'Style/StringLiterals')
        = "a"
        / rubocop:disable Style/StringLiterals
        - if b
          = "c"
        / rubocop:enable Style/StringLiterals
        - else
          = "d"
          / rubocop:disable Style/StringLiterals
          = "e"
          / rubocop:enable Style/StringLiterals
        = "f"
      SLIM
    ).to eq(
      [
        '1:3 Style/StringLiterals',
        '7:5 Style/StringLiterals',
        '11:3 Style/StringLiterals'
      ]
    )
  end

  it 'does not respect text like directives' do
    expect(
      inspect_template(<<~SLIM)
        javascript:
          / rubocop:disable Style/StringLiterals
        | / rubocop:disable Style/StringLiterals
        /! rubocop:disable Style/StringLiterals
        = "a"
      SLIM
    ).to eq(['5:3 Style/StringLiterals'])
  end

  it 'reports unnecessary directives in Slim comments without changing them' do
    template = <<~SLIM
      / rubocop:disable Style/StringLiterals
      = a
      / rubocop:enable Style/StringLiterals
    SLIM
    expect(inspect_template(template)).to include('1:1 Lint/RedundantCopDisableDirective')
    expect(autocorrect(template)).to eq(template)
  end

  it 'respects directives after a block' do
    expect(
      inspect_template(<<~SLIM)
        - foo("a").each do |b| # rubocop:disable Style/StringLiterals
          = b
      SLIM
    ).to be_empty
  end

  it 'autocorrects the template' do
    expect(
      autocorrect(<<~SLIM)
        - if !a
          p class=foo(:b=>1) data="\#{"c"}" = "日本語"
        - array.each do |element|
          = render "d", element:
        ruby:
          e = "e"
          puts(e)
      SLIM
    ).to eq(<<~SLIM)
      - unless a
        p class=foo(b: 1) data="\#{'c'}" = '日本語'
      - array.each do |element|
        = render 'd', element:
      ruby:
        e = 'e'
        puts(e)
    SLIM
  end

  it 'accepts corrections by Symbol' do
    processed_source = described_class.new(RuboCop::ProcessedSource.new("= foo\n", 3.3, 'dummy.slim'))
    corrector = RuboCop::Cop::Corrector.new(processed_source)
    corrector.replace(processed_source.ast, :bar)
    expect(corrector).not_to be_empty
  end

  it 'understands the type of variables on autocorrection' do
    expect(
      autocorrect(<<~SLIM)
        - count = 3
        = count -1
      SLIM
    ).to eq(<<~SLIM)
      - count = 3
      = count - 1
    SLIM
  end

  it 'autocorrects the template with CRLF' do
    expect(autocorrect("- if a\r\n  = \"b\"\r\n")).to eq("- if a\n  = 'b'\n")
  end

  it 'does not apply corrections which break the template' do
    template = <<~SLIM
      - if !a.nil?
        = b
      - else
        = c
    SLIM
    expect(inspect_template(template)).to eq(['1:3 Style/NegatedIfElseCondition'])
    expect(autocorrect(template)).to eq(template)
  end

  it 'adds todo comments only where they do not break the rendering' do
    expect(
      autocorrect(<<~SLIM, '--disable-uncorrectable')
        - eval(a)
        = eval(b)
        p class=eval(c) d
        - eval(e)
          = f
      SLIM
    ).to eq(<<~SLIM)
      - eval(a) # rubocop:todo Security/Eval
      = eval(b)
      p class=eval(c) d
      - eval(e)
        = f
    SLIM
  end

  it 'reports syntax errors of Ruby in the template' do
    expect(inspect_template("p\n= foo(\n").map { |offense| offense.split.last }.uniq).to eq(['Lint/Syntax'])
  end

  it 'reports syntax errors of Slim and continues to inspect other templates' do
    File.write("#{directory}/other.slim", "= \"a\"\n")
    expect(
      inspect_template(<<~SLIM, 'other.slim')
        div
            p "日本語"
          = "b"
      SLIM
    ).to contain_exactly('3:3 Lint/Syntax', '1:3 Style/StringLiterals')
  end

  it 'does not change templates with syntax errors of Slim' do
    template = "div\r\n    p a\r\n  = \"b\"\r\n"
    expect(autocorrect(template, '--disable-uncorrectable')).to eq(template)
  end

  it 'ignores spacing and blank lines that belong to the template' do
    template = "p Hello  \np  Hello\n\np a\n- items.each do |item|\n\n  = item\n"
    expect(inspect_template(template)).to eq([])
  end

  it 'reports spacing offenses in Ruby without changing neighboring HTML' do
    template = "p Hello  \n= foo  +  1\n"
    cops = 'Layout/ExtraSpacing,Layout/TrailingWhitespace'
    expect(inspect_template(template, '--only', cops)).to eq(
      ['2:6 Layout/ExtraSpacing', '2:9 Layout/ExtraSpacing']
    )
    expect(autocorrect(template, '--only', cops)).to eq("p Hello  \n= foo + 1\n")
  end

  it 'reports trailing whitespace after Ruby and extra blank lines in a ruby filter' do
    template = [
      "= foo  \n",
      "ruby:\n",
      "  foo  +  1\n",
      "  bar = 1  \n",
      "\n",
      "\n",
      "  baz = 2\n",
      "  items.each do |item|\n",
      "\n",
      "    puts item\n",
      "  end\n"
    ].join
    cops = [
      'Layout/TrailingWhitespace',
      'Layout/EmptyLines',
      'Layout/EmptyLinesAroundBlockBody',
      'Layout/ExtraSpacing'
    ].join(',')
    expect(inspect_template(template, '--only', cops)).to eq(
      [
        '1:7 Layout/TrailingWhitespace',
        '3:6 Layout/ExtraSpacing',
        '3:9 Layout/ExtraSpacing',
        '4:10 Layout/TrailingWhitespace',
        '6:1 Layout/EmptyLines',
        '9:1 Layout/EmptyLinesAroundBlockBody'
      ]
    )
  end

  it 'reports array and parenthesis layout in Ruby and keeps the template valid' do
    template = <<~SLIM
      = [1,
          2]
      = foo(1,
        )
    SLIM
    cops = 'Layout/ArrayAlignment,Layout/ClosingParenthesisIndentation'
    expect(inspect_template(template, '--only', cops)).to eq(
      ['2:5 Layout/ArrayAlignment', '4:3 Layout/ClosingParenthesisIndentation']
    )
    expect(autocorrect(template, '--only', cops)).to eq(<<~SLIM)
      = [1,
         2]
      = foo(1,
           )
    SLIM
  end

  it 'reports a mis-indented hash brace in a ruby filter' do
    template = <<~SLIM
      ruby:
        foo = { a: 1,
          b: 2
          }
    SLIM
    expect(inspect_template(template, '--only', 'Layout/MultilineHashBraceLayout')).to eq(
      ['4:5 Layout/MultilineHashBraceLayout']
    )
    expect(autocorrect(template, '--only', 'Layout/MultilineHashBraceLayout')).to eq(<<~SLIM)
      ruby:
        foo = { a: 1,
          b: 2}
    SLIM
  end

  it 'reports an empty template' do
    expect(inspect_template('', '--only', 'Lint/EmptyFile')).to eq(['1:1 Lint/EmptyFile'])
  end

  it 'keeps RuboCop directives in Slim comments effective' do
    expect(
      inspect_template(<<~SLIM, '--only', 'Layout/ExtraSpacing,Layout/CommentIndentation')
        / rubocop:disable Layout/ExtraSpacing
        = foo + 1
        / rubocop:enable Layout/ExtraSpacing
        = bar  +  1
      SLIM
    ).to eq(['4:6 Layout/ExtraSpacing', '4:9 Layout/ExtraSpacing'])
  end
end
