# frozen_string_literal: true

require 'prism'
require 'slimi'

module RuboCop
  module Slim
    class RubyGenerator
      BLOCK_REGEXP = ::Slimi::Filters::EndInserter::Expression::IF_REGEXP
      BRANCH_REGEXP = ::Slimi::Filters::EndInserter::Expression::ELSE_REGEXP
      DIRECTIVE_REGEXP = /\A\s*rubocop:/
      OUTPUT_BLOCK_REGEXP = ::Slimi::Filters::Output::IF_REGEXP
      WITHOUT_DO_REGEXP = ::Slimi::Filters::DoInserter::VALID_RUBY_LINE_REGEXP

      # Keep `ruby:` bodies as is, so that their positions are available.
      class Interpolation < ::Slimi::Filters::Interpolation
        def on_slimi_embedded(
          type,
          expression,
          attributes
        )
          type == 'ruby' ? [:slimi, :embedded, type, expression, attributes] : super
        end
      end

      # @return [Array<Array(Integer, Integer)>] Positions of Ruby in the template.
      attr_reader :chunks

      # @return [String]
      attr_reader :code

      # @return [RuboCop::Slim::SourceMap]
      attr_reader :source_map

      # @return [Array<String>] Inserted keywords, and `#` for comments that break the rendering.
      attr_reader :structure

      # @param [String] template
      # @param [String] path
      def initialize(
        template,
        path
      )
        @template = template
        @chunks = []
        @directives = []
        @insertions = []
        @unsafe_comments = []
        walk(Interpolation.new.call(::Slimi::Parser.new(file: path).call(template)))
        @chunks = @chunks.uniq.sort
        @structure = @insertions.map { |_, text| text[/\w+/] } + @unsafe_comments
        @code, @source_map = generate
      end

      private

      # @return [String]
      def blanked_template
        result = @template.gsub(/[^\n]/, ' ')
        @chunks.each { |begin_, end_| result[begin_...end_] = @template[begin_...end_] }
        @directives.each { |begin_, text| result[begin_, text.length + 1] = "##{text}" }
        result
      end

      def empty?(node)
        case node.first
        when :multi
          node.drop(1).all? { |child| empty?(child) }
        when :newline
          true
        else
          false
        end
      end

      def ends_with_comment?(
        begin_,
        end_
      )
        line = @template[begin_...end_].lines.last.to_s
        line.include?('#') &&
          ::Prism.parse_comments(line).any? { |comment| comment.location.end_offset == line.bytesize }
      end

      def generate
        ruby = blanked_template
        insert_separators(ruby)
        insertions = @insertions.each_with_index.sort_by { |(position, _), index| [position, index] }.map(&:first)
        SourceMap.build(ruby, insertions)
      end

      # @return [String] Code with `do` if needed.
      def insert_do(
        code,
        content
      )
        return code if code.match?(WITHOUT_DO_REGEXP) || empty?(content)

        chunk = @chunks.last
        @insertions << [chunk.last, ' do'] unless ends_with_comment?(*chunk)
        "#{code} do"
      end

      def insert_end(index)
        chunk = @chunks.drop(index).max_by(&:last)
        @insertions << [chunk.last, ends_with_comment?(*chunk) ? "\nend" : '; end']
      end

      def insert_separators(ruby)
        inserted = @insertions.to_h
        @chunks.each do |begin_, end_|
          next if inserted.key?(end_) || ends_with_comment?(begin_, end_)

          if ruby[end_] == ' '
            ruby[end_] = ';'
          else
            @insertions << [end_, ';']
          end
        end
      end

      def walk(node)
        return unless node.is_a?(::Array)

        if node[0] == :multi
          walk_multi(node.drop(1))
        elsif node[0..1] == %i[slimi position]
          walk_position(node)
        elsif node[0..2] == [:slimi, :embedded, 'ruby']
          walk_embedded_ruby(node)
        else
          node.each { |child| walk(child) }
        end
      end

      def walk_comment(node)
        @directives << [node[2] - 1, node[4]] if node[4].match?(DIRECTIVE_REGEXP)
      end

      def walk_embedded_ruby(node)
        lines = node[3].grep(::Array).select { |child| child[1] == :interpolate }
        return if lines.empty?

        begin_ = (@template.rindex("\n", lines.first[2] - 1) || -1) + 1
        @chunks << [begin_, lines.last[3]]
      end

      def walk_multi(nodes)
        block_index = nil
        nodes.each do |node|
          next walk_comment(node) if node[0..1] == %i[slimi comment]

          inner = node[0..1] == %i[slimi position] ? node[4] : node
          control = inner[0..1] == %i[slimi control]
          if block_index && inner[0] != :newline && !(control && inner[2].match?(BRANCH_REGEXP))
            insert_end(block_index)
            block_index = nil
          end
          index = block_index || @chunks.length
          walk(node)
          next unless control

          opened = inner[2].match?(BLOCK_REGEXP) || !(inner[2].match?(WITHOUT_DO_REGEXP) || empty?(inner[3]))
          block_index = opened ? index : nil
        end
        insert_end(block_index) if block_index
      end

      def walk_position(node)
        _, _, begin_, end_, inner = node
        return walk(inner) unless inner.is_a?(::Array) && inner[0] == :slimi

        end_ -= 1 while end_ > begin_ && @template[end_ - 1].match?(/\s/)
        index = @chunks.length
        @chunks << [begin_, end_]
        @unsafe_comments << '#' if inner[1] != :control && ends_with_comment?(begin_, end_)
        case inner[1]
        when :control
          insert_do(inner[2], inner[3])
          walk(inner[3])
        when :output
          code = insert_do(inner[3], inner[4])
          walk(inner[4])
          insert_end(index) if code.match?(OUTPUT_BLOCK_REGEXP)
        when :attrvalue, :splat
          nil
        else
          walk(inner)
        end
      end
    end
  end
end
