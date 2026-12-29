# frozen_string_literal: true

module RuboCop
  module Slim
    class SourceMap
      Segment = ::Struct.new(
        :begin_pos,
        :template_begin_pos,
        :width,
        :after_keyword
      )
      private_constant :Segment

      # @param [String] ruby Ruby at the same positions as the template.
      # @param [Array<Array(Integer, String)>] insertions Positions and texts, sorted by position.
      # @return [Array(String, RuboCop::Slim::SourceMap)]
      def self.build(
        ruby,
        insertions
      )
        code = +''
        segments = []
        position = 0
        after_keyword = false
        [*insertions, [ruby.length, '']].each do |at, text, removed|
          segments << Segment.new(code.length, position, at - position, after_keyword)
          code << ruby[position...at] << text
          position = at + removed.to_i
          after_keyword = text.match?(/\w/)
        end
        [code, new(segments)]
      end

      # @param [Array<Segment>] segments
      def initialize(segments)
        @segments = segments
      end

      # @param [Integer] position
      # @return [Integer]
      def nearest_template_position(position)
        segment = segment_at(position)
        segment.template_begin_pos + [position - segment.begin_pos, segment.width].min
      end

      # @param [Integer] position
      # @return [Integer, nil] nil if it is in or right after an inserted keyword.
      def template_position(position)
        segment = segment_at(position)
        distance = position - segment.begin_pos
        return if distance > segment.width
        return if distance.zero? && segment.after_keyword

        segment.template_begin_pos + distance
      end

      private

      def segment_at(position)
        @segments[@segments.bsearch_index { |segment| segment.begin_pos > position }.to_i - 1]
      end
    end
  end
end
