# frozen_string_literal: true

require 'rubocop'

module RuboCop
  module Slim
    module Syntax
      private

      def add_offense_from_diagnostic(
        diagnostic,
        _ruby_version
      )
        return super unless processed_source.is_a?(InvalidSlimSource)

        add_offense(diagnostic.location, message: diagnostic.message, severity: diagnostic.level)
      end
    end
    ::RuboCop::Cop::Lint::Syntax.prepend(Syntax)
  end
end
