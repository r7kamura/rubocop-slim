# frozen_string_literal: true

module RuboCop
  module Slim
    autoload :ConfigLoader, 'rubocop/slim/config_loader'
    autoload :InvalidSlimSource, 'rubocop/slim/invalid_slim_source'
    autoload :LiteralIndentation, 'rubocop/slim/literal_indentation'
    autoload :ParseError, 'rubocop/slim/parse_error'
    autoload :RubyExtractor, 'rubocop/slim/ruby_extractor'
    autoload :RubyGenerator, 'rubocop/slim/ruby_generator'
    autoload :SlimSource, 'rubocop/slim/slim_source'
    autoload :SourceMap, 'rubocop/slim/source_map'
  end
end

require_relative 'slim/cop'
require_relative 'slim/corrector'
require_relative 'slim/plugin'
require_relative 'slim/syntax'
require_relative 'slim/version'
