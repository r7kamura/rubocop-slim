# frozen_string_literal: true

require 'rubocop'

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
              processed_source: SlimSource.new(processed_source)
            }
          ]
        end
      end
    end
  end
end
