# frozen_string_literal: true

module RuboCop
  module Slim
    class ParseError < StandardError
      attr_reader :column, :line_number

      # @param [Slimi::Diagnostic] diagnostic
      def initialize(diagnostic)
        super(diagnostic.message)
        @column = diagnostic.location.start_character_column + 1
        @line_number = diagnostic.location.start_line
      end
    end
  end
end
