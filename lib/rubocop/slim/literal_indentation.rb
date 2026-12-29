# frozen_string_literal: true

module RuboCop
  module Slim
    class LiteralIndentation
      def self.lines(source)
        lines = []
        heredocs = 0
        ::Prism.lex(source).value.each do |token,|
          heredocs += 1 if token.type == :HEREDOC_START
          heredocs -= 1 if token.type == :HEREDOC_END
          next unless heredocs.zero? && token.type == :STRING_CONTENT

          location = token.location
          (location.start_line + 1).upto(location.end_line) { |number| lines << number }
        end
        lines
      end

      attr_reader :edits

      def initialize
        @edits = []
      end

      def collect(
        position,
        source,
        start_column
      )
        return unless source.include?("\n")

        lines = self.class.lines(source)
        return if lines.empty?

        collect_lines(position, source, lines, start_column)
      end

      def restore(
        range,
        text
      )
        edits = @edits.select { |position,| range.begin_pos <= position && position < range.end_pos }
        return if edits.empty?
        return text unless text.include?("\n")

        lines = text.lines
        numbers = self.class.lines(text)
        return unless numbers.size == edits.size

        numbers.zip(edits).each do |number, (position, padding, length)|
          line = lines[number - 1]
          return nil unless line&.start_with?(padding)

          line[0, padding.length] = range.source_buffer.source[position, length]
        end
        lines.join
      end

      def signature(replacements = [])
        @edits.filter_map do |position, padding, length, width|
          next if replacements.any? do |range, text|
            range.begin_pos <= position && position < range.end_pos && !text.to_s.include?("\n")
          end

          [padding, length, width]
        end
      end

      private

      def collect_lines(
        position,
        source,
        lines,
        start_column
      )
        baseline = nil
        source.each_line.with_index(1) do |line, number|
          indent = line[/\A[ \t]*/]
          width = number == 1 && start_column.positive? ? start_column : expanded_width(indent)
          baseline = [baseline || width, width].min unless line.strip.empty?
          if number == lines.first
            lines.shift
            record(position, indent, width, line.strip.empty? ? width : baseline)
          end
          position += line.length
        end
      end

      def expanded_width(indent)
        return indent.length unless indent.include?("\t")

        indent.each_char.reduce(0) do |column, character|
          character == "\t" ? column + 4 - (column % 4) : column + 1
        end
      end

      def record(
        position,
        indent,
        width,
        baseline
      )
        if indent.include?("\t")
          @edits << [position, ' ' * (width - baseline), indent.length, width]
        elsif baseline.positive?
          @edits << [position, '', baseline, width]
        end
      end
    end
  end
end
