# frozen_string_literal: true

module RuboCop
  module Slim
    class ParseError < ::StandardError
      attr_reader :offset

      # @param [Slimi::Diagnostic] diagnostic
      def initialize(diagnostic)
        super(diagnostic.error_class ? diagnostic.error_class.name.split('::').last : diagnostic.message)
        @offset = diagnostic.location.start_character_offset
      end
    end
  end
end
