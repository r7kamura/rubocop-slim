# frozen_string_literal: true

RSpec.describe RuboCop::Slim::SlimSource do
  def correctable?(
    template,
    fragment,
    replacement
  )
    source = described_class.new(RuboCop::ProcessedSource.new(template, 3.3, 'view.slim'))
    offset = source.buffer.source.index(fragment)
    corrector = RuboCop::Cop::Corrector.new(source.buffer)
    corrector.replace(Parser::Source::Range.new(source.buffer, offset, offset + fragment.length), replacement)
    source.correctable?(corrector)
  end

  it 'allows only the expression inside an attributed filter interpolation' do
    template = <<~'SLIM'
      javascript type="module":
        日#{x}
    SLIM
    expect(correctable?(template, 'x', 'y')).to be(true)
    expect(correctable?(template, ' x', ' y')).to be(false)
  end

  it 'protects line continuations while allowing edits on the continued line' do
    template = "= foo a,\n  b\n"
    expect(correctable?(template, 'b', 'c')).to be(true)
    expect(correctable?(template, ",\n  ", ', ')).to be(false)
  end

  it 'protects a backslash continuation' do
    template = "= a + \\\n  b\n"
    expect(correctable?(template, " \\\n  ", ' ')).to be(false)
  end

  it 'allows a multiline key to be replaced with its escaped value' do
    template = <<~SLIM
      ruby:
        h = { 'a
        b': 1 }
    SLIM
    key = <<~RUBY.chomp
      'a
      b'
    RUBY

    expect(correctable?(template, key, '"a\nb"')).to be(true)
  end

  it 'restores the indentation of a literal when expanding a modifier' do
    template = <<~SLIM
      ruby:
        x = 'a
          b' if ok
      = x
    SLIM
    fragment = <<~RUBY.chomp
      x = 'a
        b' if ok
    RUBY
    replacement = <<~RUBY.chomp
      if ok
          x = 'a
        b'
        end
    RUBY

    expect(correctable?(template, fragment, replacement)).to be(true)
    expect(correctable?(template, fragment, replacement.sub('  b', '    b'))).to be(false)
  end

  it 'allows multiline replacements inside a Ruby filter' do
    expect(correctable?("ruby:\n  foo a,\n  b\n", ",\n  ", ', ')).to be(true)
  end

  it 'rejects edits spanning a generated keyword' do
    expect(correctable?("- items.each\n  = x\n", 'each do', 'map do')).to be(false)
  end

  it 'rejects a failed reparse even when it returns a document' do
    template = "= x\n"
    result = Slimi::ParseResult.new(
      document: Slimi.parse(template).document,
      errors: Slimi.parse("div\n  $\n").errors
    )
    allow(Slimi).to receive(:parse).and_call_original
    allow(Slimi).to receive(:parse).with("= y\n", filename: 'view.slim').and_return(result)
    expect(correctable?(template, 'x', 'y')).to be(false)
  end
end
