# frozen_string_literal: true

RSpec.describe RuboCop::Slim::ParseError do
  it 'leaves the filename to the offense formatter' do
    diagnostic = Slimi::Diagnostic.new(
      Slimi::Source.new('x').location,
      'Invalid expression',
      filename: 'view.slim',
      message: 'view.slim: Invalid expression'
    )
    expect(described_class.new(diagnostic).message).to eq('Invalid expression')
  end
end
