# frozen_string_literal: true

module EnumMachine
  module BuildEnumDecorator
    def self.call(attr, strict_enum_value:)
      enum_const_name = attr.to_s.upcase

      Module.new do
        class_eval <<-RUBY, __FILE__, __LINE__ + 1
          # def state
          #   enum_value = super()
          #   return unless enum_value
          #
          #   return @__enum_value_state if @__enum_value_state == enum_value
          #
          #   @__enum_value_state =
          #     if true
          #       self.class::STATE.value_attribute_mapping.fetch(enum_value).dup
          #     else
          #       self.class::STATE.value_attribute_mapping[enum_value].dup ||
          #         self.class::STATE::VALUE_CLASS.new(enum_value)
          #     end
          #   @__enum_value_state.record = self
          #   @__enum_value_state.freeze
          # end
          #
          # def initialize_dup(other)
          #   @__enum_value_state = nil
          #   super
          # end
          #
          # def initialize_clone(other, ...)
          #   @__enum_value_state = nil
          #   super
          # end

          def #{attr}
            enum_value = super()
            return unless enum_value

            return @__enum_value_#{attr} if @__enum_value_#{attr} == enum_value

            @__enum_value_#{attr} =
              if #{strict_enum_value}
                self.class::#{enum_const_name}.value_attribute_mapping.fetch(enum_value).dup
              else
                self.class::#{enum_const_name}.value_attribute_mapping[enum_value].dup ||
                  self.class::#{enum_const_name}::VALUE_CLASS.new(enum_value)
              end
            @__enum_value_#{attr}.record = self
            @__enum_value_#{attr}.freeze
          end

          def initialize_dup(other)
            @__enum_value_#{attr} = nil
            super
          end

          def initialize_clone(other, ...)
            @__enum_value_#{attr} = nil
            super
          end
        RUBY
      end
    end
  end
end
