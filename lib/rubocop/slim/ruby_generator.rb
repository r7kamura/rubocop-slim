# frozen_string_literal: true

require 'prism'
require 'slimi'

module RuboCop
  module Slim
    class RubyGenerator
      BLOCK_REGEXP = /\A(if|begin|unless|else|elsif|in|when|rescue|ensure)\b|\bdo\s*(\|[^|]*\|)?\s*$/
      BRANCH_REGEXP = /\A(else|elsif|in|when|rescue|ensure)\b/
      DIRECTIVE_REGEXP = /\A\s*rubocop:/
      INLINE_INTERPOLATION_REGEXP = /(?<!\\)#(?<braces>\{(?:[^{}\r\n]++|\g<braces>)*\})/
      OUTPUT_BLOCK_REGEXP = /\A(if|unless)\b|\bdo\s*(\|[^|]*\|)?\s*$/
      WITHOUT_DO_REGEXP = /(\A(if|unless|else|elsif|in|when|begin|rescue|ensure|case)\b)|\bdo\s*(\|[^|]*\|\s*)?\Z/

      # @return [Array<Array(Integer, Integer)>] Positions of Ruby in the template.
      attr_reader :chunks

      # @return [String]
      attr_reader :code

      attr_reader :literal_indentation

      # @return [RuboCop::Slim::SourceMap]
      attr_reader :source_map

      # @return [Array<String>] Inserted keywords, and tokens that affect Slim rendering.
      attr_reader :structure

      # @param [String] template
      # @param [String] path
      def initialize(
        template,
        path
      )
        @template = template
        @chunks = []
        @embedded_chunks = []
        @directives = []
        @insertions = []
        @literal_indentation = LiteralIndentation.new
        @unsafe_tokens = []
        walk_children(parse_document(path))
        @chunks = @chunks.uniq.sort
        @structure = @insertions.map { |_, text| text[/\w+/] } + @unsafe_tokens
        @code, @source_map = generate
      end

      # @return [Array<Array(Integer, Integer)>] Positions of RuboCop directives in the template.
      def directive_ranges
        @directives.map { |begin_, text| [begin_, begin_ + text.length + 1] }
      end

      def embedded_chunk?(chunk)
        @embedded_chunks.include?(chunk)
      end

      private

      # @return [String]
      def blanked_template
        result = @template.gsub(/[^\n]/, ' ')
        @chunks.each { |begin_, end_| result[begin_...end_] = @template[begin_...end_] }
        @directives.each { |begin_, text| result[begin_, text.length + 1] = "##{text}" }
        result
      end

      def branch?(node)
        node.is_a?(::Slimi::ControlNode) && node.ruby_source.match?(BRANCH_REGEXP)
      end

      def empty_body?(node)
        node.body.all? { |child| child.is_a?(::Slimi::SlimCommentNode) }
      end

      def ends_with_comment?(
        chunk,
        source = @template[chunk.first...chunk.last]
      )
        return false unless source.include?('#') && source.match?(/#[^#\n]*\z/)

        @trailing_comments ||= {}
        @trailing_comments.fetch(chunk) do
          @trailing_comments[chunk] = ::Prism.parse_comments(source).any? do |comment|
            comment.location.end_offset == source.bytesize
          end
        end
      end

      def ends_with_heredoc?(source)
        source.include?('<<') && ::Prism.lex(source).value.any? do |token, _|
          token.type == :HEREDOC_END && token.location.end_offset == source.bytesize
        end
      end

      def generate
        ruby = blanked_template
        insert_separators(ruby)
        edits = @insertions + @literal_indentation.edits
        insertions = edits.each_with_index.sort_by { |(position, _), index| [position, index] }.map(&:first)
        SourceMap.build(ruby, insertions)
      end

      # @return [String] Code with `do` if needed.
      def insert_do(node)
        code = node.ruby_source
        return code if code.match?(WITHOUT_DO_REGEXP) || empty_body?(node)

        chunk = @chunks.last
        @insertions << [chunk.last, ' do'] unless ends_with_comment?(chunk)
        "#{code} do"
      end

      def insert_end(index)
        chunk = @chunks.drop(index).max_by(&:last)
        separator = separator_for(chunk)
        @insertions << [chunk.last, separator ? "#{separator} end" : "\nend"]
      end

      def insert_separators(ruby)
        inserted = @insertions.to_h
        @chunks.each do |chunk|
          end_ = chunk.last
          next if inserted.key?(end_)

          separator = separator_for(chunk)
          next unless separator

          if separator == ';' && ruby[end_] == ' '
            ruby[end_] = ';'
          else
            @insertions << [end_, separator]
          end
        end
      end

      def opens_block?(node)
        node.ruby_source.match?(BLOCK_REGEXP) || !(node.ruby_source.match?(WITHOUT_DO_REGEXP) || empty_body?(node))
      end

      def parse_document(path)
        result = ::Slimi.parse(@template, filename: path)
        raise ParseError, result.errors.first unless result.success?

        result.document
      end

      def register_expression(
        begin_,
        end_,
        interpolation: true
      )
        end_ = trim_end(begin_, end_)
        return if interpolation && begin_ == end_

        @chunks << [begin_, end_]
        @unsafe_tokens << '#' if ends_with_comment?(@chunks.last)
      end

      def separator_for(chunk)
        source = @template[chunk.first...chunk.last]
        return if ends_with_comment?(chunk, source)
        return ';' unless embedded_chunk?(chunk)
        return if ends_with_heredoc?(source)

        source.end_with?('\\') ? "\n;" : ';'
      end

      def tag_whitespace_marker?(node)
        marker = node.whitespace_control_location || node.operator_location
        return false unless @template[marker.end_character_offset] == "'"

        operator = node.operator_location
        column = operator.start_character_column
        @template[operator.start_character_offset - column, column].match?(/\S/)
      end

      def trim_end(
        begin_,
        end_
      )
        end_ -= 1 while end_ > begin_ && @template[end_ - 1].match?(/\s/)
        end_
      end

      def walk(node)
        case node
        when ::Slimi::EmbeddedRubyNode
          walk_embedded_ruby(node)
        when ::Slimi::ControlNode, ::Slimi::OutputNode
          walk_script(node)
        when ::Slimi::InterpolatedTextNode
          walk_text(node)
        when ::Slimi::RubyNode
          walk_ruby(node)
        else
          walk_children(node)
        end
      end

      def walk_children(parent)
        block_index = nil
        parent.each_child do |node|
          next walk_comment(node) if node.is_a?(::Slimi::SlimCommentNode)

          if block_index && !branch?(node)
            insert_end(block_index)
            block_index = nil
          end
          index = block_index || @chunks.length
          walk(node)
          next unless node.is_a?(::Slimi::ControlNode)

          block_index = index if opens_block?(node)
        end
        insert_end(block_index) if block_index
      end

      def walk_comment(node)
        text = node.slice.lines.first.to_s.chomp.delete_prefix('/')
        @directives << [node.location.start_character_offset, text] if text.match?(DIRECTIVE_REGEXP)
      end

      def walk_embedded_ruby(node)
        begin_ = node.content_location.start_character_offset
        end_ = trim_end(begin_, node.content_location.end_character_offset)
        source = @template[begin_...end_]
        return if source.strip.empty?

        @chunks << [begin_, end_]
        @embedded_chunks << @chunks.last
        @literal_indentation.collect(begin_, source, node.content_location.start_character_column)
      end

      def walk_ruby(node)
        register_expression(
          node.content_location.start_character_offset,
          node.content_location.end_character_offset,
          interpolation: node.is_a?(::Slimi::InterpolationNode)
        )
      end

      def walk_script(node)
        begin_ = node.content_location.start_character_offset
        end_ = trim_end(begin_, node.content_location.end_character_offset)
        index = @chunks.length
        @chunks << [begin_, end_]
        if node.is_a?(::Slimi::OutputNode)
          @unsafe_tokens << '#' if ends_with_comment?(@chunks.last)
          @unsafe_tokens << "'" if tag_whitespace_marker?(node)
        end
        code = insert_do(node)
        walk_children(node)
        insert_end(index) if node.is_a?(::Slimi::OutputNode) && code.match?(OUTPUT_BLOCK_REGEXP)
      end

      def walk_text(node)
        node.each_child do |part|
          next unless part.is_a?(::Slimi::InterpolationNode)

          if part.location.start_line == part.location.end_line
            walk_ruby(part)
          else
            walk_text_lines(part)
          end
        end
      end

      def walk_text_lines(node)
        offset = node.location.start_character_offset
        node.slice.scan(INLINE_INTERPOLATION_REGEXP) do
          match = Regexp.last_match
          width = match[:braces].start_with?('{{') && match[:braces].end_with?('}}') ? 2 : 1
          register_expression(offset + match.begin(:braces) + width, offset + match.end(:braces) - width)
        end
      end
    end
  end
end
