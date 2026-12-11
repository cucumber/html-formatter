# frozen_string_literal: true

require 'tmpdir'

describe Cucumber::HTMLFormatter::AssetsLoader do
  describe '#template' do
    it 'reads the content of assets/index.mustache' do
      expect(File).to receive(:read).with(a_string_ending_with('assets/index.mustache'), mode: 'rb:UTF-8')

      described_class.template
    end
  end

  describe '#css' do
    it 'reads the content of assets/main.css' do
      expect(File).to receive(:read).with(a_string_ending_with('assets/main.css'), mode: 'rb:UTF-8')

      described_class.css
    end
  end

  describe '#script' do
    let(:content) { "before\x1Aafter" }

    it 'reads the content of assets/main.js' do
      expect(File).to receive(:read).with(a_string_ending_with('assets/main.js'), mode: 'rb:UTF-8')

      described_class.script
    end

    it 'preserves content containing a Ctrl+Z character' do
      Dir.mktmpdir do |dir|
        File.binwrite(File.join(dir, 'main.js'), content)
        allow(described_class).to receive(:assets_path).and_return(dir)

        expect(described_class.script).to eq(content)
      end
    end
  end
end
