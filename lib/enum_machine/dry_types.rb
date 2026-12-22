# frozen_string_literal: true

require "dry-types"

module EnumMachine
  # Optional dry-types integration, loaded on first use (requires the `dry-types` gem).
  #
  #   Product::STATE.dry_type                     # any value of the enum
  #   Product::STATE.dry_type(only: %w[created])  # subset
  #   Product::STATE.dry_type(except: "created")
  #
  # Or as a builder in your types module:
  #
  #   module Types
  #     include Dry::Types()
  #     extend EnumMachine::DryTypes
  #   end
  #
  #   Types.Enum(Product::STATE, only: %w[created])
  module DryTypes
    # A strict string type: a known string is coerced to the enum value (with predicates, human_name, decorator),
    # anything outside of the allowed values raises Dry::Types::ConstraintError.
    def self.build(enum_class, only: nil, except: nil)
      raise ArgumentError, "specify either only: or except:, not both" if only && except

      values = only ? fetch_values(enum_class, only) : enum_class.values
      values -= fetch_values(enum_class, except) if except

      Dry::Types["strict.string"]
        .constructor { |value| value.is_a?(::String) ? (enum_class[value] || value) : value }
        .constrained(included_in: values)
    end

    def self.fetch_values(enum_class, values)
      Array(values).map do |value|
        enum_class[value] || raise(ArgumentError, "unknown enum value #{value.inspect}, expected one of #{enum_class.values.map(&:to_s).inspect}")
      end
    end
    private_class_method :fetch_values

    def Enum(enum_class, only: nil, except: nil) # rubocop:disable Naming/MethodName
      DryTypes.build(enum_class, only: only, except: except)
    end
  end
end
