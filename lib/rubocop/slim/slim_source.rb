# frozen_string_literal: true

require 'prism'
require 'rubocop'
require 'slimi'

module RuboCop
  module Slim
    class SlimSource < ::RuboCop::ProcessedSource
      # @param [RuboCop::ProcessedSource] processed_source
      def initialize(processed_source)
        @template = processed_source.raw_source.gsub("\r\n", "\n")
        @generator = RubyGenerator.new(@template, processed_source.path)
        super(
          @generator.code,
          processed_source.ruby_version,
          processed_source.path,
          parser_engine: processed_source.parser_engine
        )
        self.config = processed_source.config
        self.registry = processed_source.registry
      end

      # @param [RuboCop::Cop::Corrector] corrector
      # @return [Boolean]
      def correctable?(corrector)
        correction = template_corrector(corrector, template_buffer)
        !correction.nil? && safe?(correction.as_replacements)
      end

      def inserted?(range)
        !range.empty? && template_range(range, template_buffer).empty?
      end

      # @param [Parser::Source::Range] range
      # @return [Boolean]
      def reportable_range?(range)
        return true unless valid_syntax?
        return true if @template.empty?
        return true if overlaps_ruby?(range)

        directive_range?(range)
      end

      # @param [Array<Array(Parser::Source::Range, #to_s)>] replacements
      # @return [Boolean]
      def safe?(replacements)
        chunks = chunks_after(replacements)
        return false unless chunks

        template = @template.dup
        replacements.reverse_each { |range, text| template[range.begin_pos...range.end_pos] = text.to_s }
        generator = RubyGenerator.new(template, path)
        generator.chunks == chunks &&
          generator.structure == @generator.structure &&
          generator.literal_indentation.signature == @generator.literal_indentation.signature(replacements) &&
          valid_ruby?(generator.code)
      rescue ParseError
        false
      end

      # @param [RuboCop::Cop::Corrector] corrector
      # @param [Parser::Source::Buffer] buffer Buffer of the template.
      # @return [RuboCop::Cop::Corrector, nil] nil if it touches what is not in the template.
      def template_corrector(
        corrector,
        buffer
      )
        result = ::RuboCop::Cop::Corrector.new(buffer)
        corrector.as_nested_actions.each do |type, range, *contents|
          begin_pos = @generator.source_map.template_position(range.begin_pos)
          end_pos = @generator.source_map.template_position(range.end_pos)
          return nil unless begin_pos && end_pos

          template_range = ::Parser::Source::Range.new(buffer, begin_pos, end_pos)
          if type == :wrap
            result.wrap(template_range, *contents)
          else
            text = contents.first
            if template_range.source != range.source
              text = @generator.literal_indentation.restore(template_range, text.to_s)
              return nil unless text
            end

            result.replace(template_range, text)
          end
        end
        result
      end

      # @param [Parser::Source::Range] range
      # @param [Parser::Source::Buffer] buffer Buffer of the template.
      # @return [Parser::Source::Range]
      def template_range(
        range,
        buffer
      )
        ::Parser::Source::Range.new(
          buffer,
          @generator.source_map.nearest_template_position(range.begin_pos),
          @generator.source_map.nearest_template_position(range.end_pos)
        )
      end

      private

      def changes_line_break?(
        range,
        text
      )
        range.source.include?("\n") || text.include?("\n") ||
          (@template[range.end_pos] == "\n" && range.source.end_with?('\\') != text.end_with?('\\'))
      end

      # @return [Array<Array(Integer, Integer)>, nil] nil if any replacement is out of the chunks.
      def chunks_after(replacements)
        edits = replacements.map do |range, text|
          chunk = @generator.chunks.find { |begin_, end_| begin_ <= range.begin_pos && range.end_pos <= end_ }
          return nil unless chunk
          return nil if !@generator.embedded_chunk?(chunk) && changes_line_break?(range, text.to_s)

          [chunk, text.to_s.length - range.size]
        end
        @generator.chunks.map do |begin_, end_|
          shift = edits.sum { |chunk, diff| chunk.last <= begin_ ? diff : 0 }
          growth = edits.sum { |chunk, diff| chunk == [begin_, end_] ? diff : 0 }
          [begin_ + shift, end_ + shift + growth]
        end
      end

      def directive_range?(range)
        mapped = template_range(range, template_buffer)
        @generator.directive_ranges.any? { |begin_pos, end_pos| overlap?(mapped, begin_pos, end_pos) }
      end

      def overlap?(
        range,
        begin_pos,
        end_pos
      )
        if range.begin_pos == range.end_pos
          range.begin_pos.between?(begin_pos, end_pos)
        else
          range.begin_pos < end_pos && begin_pos < range.end_pos
        end
      end

      def overlaps_ruby?(range)
        mapped = template_range(range, template_buffer)
        ruby_ranges.any? { |begin_pos, end_pos| overlap?(mapped, begin_pos, end_pos) }
      end

      def ruby_ranges
        @ruby_ranges ||= @generator.chunks.map do |begin_pos, end_pos|
          [begin_pos, trailing_whitespace_end(end_pos)]
        end
      end

      def template_buffer
        @template_buffer ||= ::Parser::Source::Buffer.new(path, source: @template)
      end

      def trailing_whitespace_end(end_pos)
        end_pos += 1 while end_pos < @template.length && @template[end_pos].match?(/[ \t]/)
        end_pos
      end

      def valid_ruby?(code)
        ::Prism.parse_success?(code) ||
          ::RuboCop::ProcessedSource.new(code, ruby_version, path, parser_engine: parser_engine).valid_syntax?
      end
    end
  end
end
