# frozen_string_literal: true

RSpec.describe EnumMachine::DryTypes do
  let(:state) { EnumMachine.enum(%w[created approved cancelled], i18n_scope: "test_model.state") }

  describe ".dry_type" do
    subject(:type) { state.dry_type }

    it "coerces string to enum value" do
      value = type["approved"]

      expect(value).to be_a(state::VALUE_CLASS)
      expect(value).to be_approved
      expect(value).to be_frozen
    end

    it "keeps enum value as is" do
      value = type[state::CREATED]

      expect(value).to eq(state::CREATED)
      expect(value).to be_a(state::VALUE_CLASS)
    end

    it "rejects unknown and non-string values" do
      expect { type["unknown"] }.to raise_error(Dry::Types::ConstraintError)
      expect { type[nil] }.to raise_error(Dry::Types::ConstraintError)
      expect { type[:approved] }.to raise_error(Dry::Types::ConstraintError)
    end

    it "supports valid? and optional" do
      expect(type.valid?("created")).to be true
      expect(type.valid?("unknown")).to be false
      expect(type.optional[nil]).to be_nil
      expect(type.optional["created"]).to be_created
    end

    it "limits values with only:" do
      type = state.dry_type(only: %w[created approved])

      expect(type["created"]).to be_created
      expect { type["cancelled"] }.to raise_error(Dry::Types::ConstraintError)
      expect(state.dry_type(only: state::CREATED).valid?("approved")).to be false
    end

    it "limits values with except:" do
      type = state.dry_type(except: "cancelled")

      expect(type["approved"]).to be_approved
      expect { type["cancelled"] }.to raise_error(Dry::Types::ConstraintError)
    end

    it "validates arguments" do
      expect { state.dry_type(only: "created", except: "approved") }.to raise_error(ArgumentError, /either only: or except:/)
      expect { state.dry_type(only: %w[created typo]) }.to raise_error(ArgumentError, /unknown enum value "typo"/)
      expect { state.dry_type(except: "typo") }.to raise_error(ArgumentError, /unknown enum value "typo"/)
    end

    it "works for enums defined in classes" do
      klass = Class.new { include EnumMachine[state: { enum: %w[choice in_delivery] }] }

      expect(klass::STATE.dry_type["in_delivery"]).to be_in_delivery
    end
  end

  describe "#Enum" do
    let(:types) do
      Module.new do
        include Dry::Types()
        extend EnumMachine::DryTypes
      end
    end

    it "builds the same type" do
      expect(types.Enum(state)["approved"]).to be_approved
      expect { types.Enum(state, only: "created")["approved"] }.to raise_error(Dry::Types::ConstraintError)
      expect { types.Enum(state, except: "created")["created"] }.to raise_error(Dry::Types::ConstraintError)
    end
  end
end
