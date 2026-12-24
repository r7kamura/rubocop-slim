# frozen_string_literal: true

require 'rubocop'

module RuboCop
  module Slim
    class InvalidSlimSource < ::RuboCop::ProcessedSource
      Diagnostic = ::Struct.new(
        :level,
        :location,
        :message
      )
      private_constant :Diagnostic

      # @param [RuboCop::ProcessedSource] processed_source
      # @param [Slimi::Errors::SlimSyntaxError] error
      def initialize(
        processed_source,
        error
      )
        super(
          processed_source.raw_source.gsub("\r\n", "\n").gsub(/[^\n]/, ' '),
          processed_source.ruby_version,
          processed_source.path,
          parser_engine: processed_source.parser_engine
        )
        self.config = processed_source.config
        self.registry = processed_source.registry
        diagnostics << Diagnostic.new(:fatal, error_range(error), error.class.name.split('::').last)
      end

      private

      # @return [Parser::Source::Range]
      def error_range(error)
        begin_pos = buffer.line_range(error.line_number).begin_pos + error.column - 1
        ::Parser::Source::Range.new(buffer, begin_pos, [begin_pos + 1, buffer.source.length].min)
      end
    end
  end
end
