# frozen_string_literal: true

require "enum_machine/deprecator"

RSpec.describe EnumMachine::Deprecator, :ar do
  describe "#check_active_record_marshalling!" do
    around(:each) do |example|
      original_version = ActiveRecord.marshalling_format_version
      example.run
    ensure
      ActiveRecord.marshalling_format_version = original_version
    end

    it "emits deprecation warning when marshalling_format_version is 6.1" do
      ActiveRecord.marshalling_format_version = 6.1

      expect(described_class.instance).to receive(:warn).with(
        include("ActiveRecord.marshalling_format_version < 7.1"),
      )

      described_class.instance.check_active_record_marshalling!
    end

    it "does not emit deprecation warning when marshalling_format_version is 7.1" do
      ActiveRecord.marshalling_format_version = 7.1

      expect(described_class.instance).not_to receive(:warn)

      described_class.instance.check_active_record_marshalling!
    end
  end
end
