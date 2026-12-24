# frozen_string_literal: true

RSpec.describe RuboCop::Slim::SourceMap do
  let(:result) do
    described_class.build(
      "  if a\n    b\n  c\n",
      [
        [6, ';'],
        [12, '; end'],
        [16, ';']
      ]
    )
  end

  let(:source_map) do
    result.last
  end

  describe '.build' do
    it 'inserts texts' do
      expect(result.first).to eq("  if a;\n    b; end\n  c;\n")
    end
  end

  describe '#nearest_template_position' do
    it 'returns the end of the preceding code for inserted texts' do
      expect([2, 12, 15, 18, 21].map { |position| source_map.nearest_template_position(position) }).to eq(
        [2, 11, 12, 12, 15]
      )
    end
  end

  describe '#template_position' do
    it 'returns nil in or right after inserted keywords' do
      expect([2, 12, 15, 18, 21].map { |position| source_map.template_position(position) }).to eq(
        [2, 11, nil, nil, 15]
      )
    end
  end
end
