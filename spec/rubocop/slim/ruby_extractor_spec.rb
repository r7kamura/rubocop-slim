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

    context 'with empty and whitespace-only interpolations' do
      let(:source) do
        <<~'SLIM'
          p #{1} text #{}
          p #{ } #{2}
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
          1;
               2;
      RUBY
    end

    context 'with guarded pattern matching' do
      let(:source) do
        <<~SLIM
          - case value
          - in Integer if value > 0
            = value
          - in String
          - else
            = fallback
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        case value;
        in Integer if value > 0;
          value;
        in String;
        else;
          fallback; end
      RUBY
    end

    context 'with an empty final pattern branch' do
      let(:source) do
        <<~SLIM
          - case value
          - in Integer
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        case value;
        in Integer; end
      RUBY
    end

    context 'with only Slim comments under an assignment' do
      let(:source) do
        <<~SLIM
          - count = 1
            / first
            / second
          = count
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        count = 1;


        count;
      RUBY
    end

    context 'with a Slim comment under an output expression' do
      let(:source) do
        <<~SLIM
          = title
            / note
          = body
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        title;

        body;
      RUBY
    end

    context 'with an explicit block containing only a Slim comment' do
      let(:source) do
        <<~SLIM
          = panel do
            / note
          = body
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        panel do; end

        body;
      RUBY
    end

    context 'with an implicit block containing a Slim comment and content' do
      let(:source) do
        <<~SLIM
          - items.each
            / note
            = title
        SLIM
      end

      it_behaves_like 'generates', <<-RUBY
        items.each do

          title; end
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
