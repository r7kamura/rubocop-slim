# frozen_string_literal: true

RSpec.describe RuboCop::Slim::RubyExtractor do
  describe '.call' do
    subject do
      described_class.call(
        RuboCop::ProcessedSource.new(
          source,
          3.3,
          file_path
        )
      )
    end

    let(:file_path) do
      'dummy.slim'
    end

    let(:source) do
      <<~SLIM
        a
        = b
      SLIM
    end

    shared_examples 'generates' do |expected|
      it 'generates a valid Ruby program at the same position' do
        expect(subject.length).to eq(1)
        expect(subject[0][:offset]).to eq(0)
        expect(subject[0][:processed_source].file_path).to eq(file_path)
        expect(subject[0][:processed_source].raw_source.gsub(/ +$/, '')).to eq(expected.gsub(/^ {6}/, ''))
        expect(subject[0][:processed_source]).to be_valid_syntax
      end
    end

    context 'with other file' do
      let(:file_path) do
        'dummy.rb'
      end

      it { is_expected.to be_nil }
    end

    context 'with output' do
      it_behaves_like 'generates', <<-RUBY

        b;
      RUBY
    end

    context 'with block' do
      let(:source) do
        <<~SLIM
          - array.each do |element| # comment
            = element
          p
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        array.each do |element| # comment
          element; end

      RUBY
    end

    context 'with block without `do`' do
      let(:source) do
        <<~SLIM
          = foo(bar)
            = b
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        foo(bar) do
          b; end
      RUBY
    end

    context 'with `if`, `elsif` and `else`' do
      let(:source) do
        <<~SLIM
          - if a
            p b
          - elsif c
            = d
          - else
            = e # comment
          = f
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        if a;

        elsif c;
          d;
        else;
          e # comment
      end
        f;
      RUBY
    end

    context 'with `case`' do
      let(:source) do
        <<~SLIM
          - case a
          - when b, c
            | d
          - when e then f
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        case a;
        when b, c;

        when e then f; end
      RUBY
    end

    context 'with attributes and interpolations' do
      let(:source) do
        <<~SLIM
          a href=b class="c \#{d}" *e = f
          | あ \#{g} \#{h}
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
             b;           d;   e;  f;
            g;   h;
      RUBY
    end

    context 'with a backslash at the end of a Ruby comment' do
      let(:source) do
        <<~'SLIM'
          ruby:
            puts # \
          = value
        SLIM
      end

      it_behaves_like 'generates', <<-'RUBY'

        puts # \
        value;
      RUBY
    end

    context 'with `ruby:` block' do
      let(:source) do
        <<~SLIM
          ruby:
            if a
              b
            end
          = c
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY

        if a
          b
        end;
        c;
      RUBY
    end

    context 'with omitted hash value at the end of a line' do
      let(:source) do
        <<~SLIM
          = render a, b:
          = c
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        render a, b:;
        c;
      RUBY
    end
  end
end
