# frozen_string_literal: true

require 'rubocop'

module RuboCop
  module Slim
    module Corrector
      def initialize(source)
        processed_source = source.respond_to?(:processed_source) ? source.processed_source : source
        @slim_source = processed_source if processed_source.is_a?(SlimSource)
        super
      end

      def empty?
        super || (!@slim_source.nil? && !@slim_source.correctable?(self))
      end

      def import!(
        other,
        offset: 0
      )
        slim_source = other.slim_source
        return super unless slim_source
        return self if other.as_replacements.empty?

        correction = slim_source.template_corrector(other, source_buffer)
        raise ::Parser::ClobberingError unless correction
        raise ::Parser::ClobberingError unless slim_source.safe?(merge(correction).as_replacements)

        merge!(correction)
      end

      def merge!(other)
        return import!(other) if other.slim_source && !source_buffer.equal?(other.source_buffer)

        super
      end

      protected

      attr_reader :slim_source
    end
    ::RuboCop::Cop::Corrector.prepend(Corrector)
  end
end
