# frozen_string_literal: true

require 'rubocop'
require 'slimi'

module RuboCop
  module Slim
    # Extract Ruby codes from Slim template.
    class RubyExtractor
      class << self
        # @param [RuboCop::ProcessedSource] processed_source
        # @return [Array<Hash>, nil]
        def call(processed_source)
          return unless processed_source.path&.end_with?('.slim')

          [
            {
              offset: 0,
              processed_source: slim_source(processed_source)
            }
          ]
        end

        private

        # @return [RuboCop::ProcessedSource]
        def slim_source(processed_source)
          SlimSource.new(processed_source)
        rescue ParseError, ::Slimi::Errors::SlimSyntaxError => e
          InvalidSlimSource.new(processed_source, e)
        end
      end
    end
  end
end
