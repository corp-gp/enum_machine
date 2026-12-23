# frozen_string_literal: true

module EnumMachine
  module AttributePersistenceMethods
    def self.[](attr, enum_values)
      Module.new do
        define_singleton_method(:extended) do |klass|
          enum_values.each do |enum_value|
            enum_name = Inflector.underscore(enum_value)

            klass.class_eval <<-RUBY, __FILE__, __LINE__ + 1
              # def to_created!
              #   owner.update!('state' => 'created')
              # end

              def to_#{enum_name}!
                owner.update!('#{attr}' => '#{enum_value}')
              end
            RUBY
          end
        end
      end
    end
  end
end
