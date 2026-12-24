# frozen_string_literal: true

require 'rubocop'

module RuboCop
  module Slim
    module Cop
      private

      def attempt_correction(
        range,
        corrector
      )
        return :unsupported if !corrector && disable_uncorrectable? && !todo_comment_insertable?(range)

        super
      end

      def range_for_original(range)
        return super unless processed_source.is_a?(SlimSource)

        processed_source.template_range(range, @current_original.buffer)
      end

      def todo_comment_insertable?(range)
        return false if processed_source.is_a?(InvalidSlimSource)

        !processed_source.is_a?(SlimSource) || processed_source.correctable?(disable_offense(range))
      end
    end
    ::RuboCop::Cop::Base.prepend(Cop)
  end
end
