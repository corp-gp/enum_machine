# frozen_string_literal: true

RSpec.describe "DriverActiveRecord", :ar do
  let(:model) do
    Class.new(TestModel) do
      enum_machine :state, %w[choice in_delivery]
      enum_machine :color, %w[red green blue]
    end
  end

  it "check answer methods" do
    m = model.new(state: "choice", color: "red")

    expect(m.state).to be_choice
    expect(m.color).to be_red
    expect(m.state).not_to be_in_delivery
    expect(m.color).not_to be_blue
  end

  it "assign new value" do
    m = model.new(color: "red")
    expect(m.color).not_to be_blue

    m.color = "blue"
    expect(m.color).to be_blue
    expect(m.color.frozen?).to be true
  end

  it "works with custom value, not defined in enum list" do
    m = model.new(color: "wrong")

    expect(m.color).to eq("wrong")
    expect(m.color.red?).to be(false)
    expect(m.color.frozen?).to be true
    expect { m.color.wrong? }.to raise_error(NoMethodError)
  end

  it "does not pollute enum [] lookup or value_attribute_mapping after reading custom value" do
    m = model.new(color: "wrong")

    expect(m.color).to eq("wrong")
    expect(model::COLOR["wrong"]).to be_nil
    expect(model::COLOR.value_attribute_mapping).to be_frozen
    expect(model::COLOR.value_attribute_mapping.key?("wrong")).to be(false)
  end

  it "test I18n" do
    I18n.load_path = Dir["#{File.expand_path('spec/locales')}/*.yml"]
    I18n.default_locale = :ru

    m = model.new(color: "red")
    expect(m.color.human_name).to eq "Красный"
    expect(model::COLOR.human_name_for("red")).to eq "Красный"
    expect(model::COLOR::RED.human_name).to eq "Красный"
    expect(model::COLOR["red"].human_name).to eq "Красный"
  end

  context "when enum in CamelCase" do
    let(:model_camel) do
      Class.new(TestModel) do
        enum_machine :state, %w[OrderCourier OrderPost]
      end
    end

    it "check answer methods" do
      m = model_camel.new(state: "OrderCourier")

      expect(m.state).to be_order_courier
      expect(m.state).not_to be_order_post
    end

    it "returns state string" do
      expect(model_camel::STATE::ORDER_COURIER).to eq "OrderCourier"
      expect(model_camel::STATE::ORDER_COURIER__ORDER_POST).to eq %w[OrderCourier OrderPost]
    end
  end

  context "when enum applied on store field" do
    let(:model_store) do
      Class.new(TestModel) do
        store :params, accessors: [:fine_tuning], coder: JSON
        enum_machine :fine_tuning, %w[good excellent]
        enum_machine :state, %w[choice in_delivery]
      end
    end

    it "set store field" do
      m = model_store.new(fine_tuning: "good", state: "choice")

      expect(m.fine_tuning).to be_good
      expect(m.fine_tuning).not_to be_excellent
    end
  end

  context "when with value_decorator" do
    let(:decorator) do
      Module.new do
        def am_i_choice?
          self == "choice"
        end

        def label
          "#{self} #{record.color}"
        end
      end
    end

    let(:model_with_decorator) do
      value_decorator = decorator
      Class.new(TestModel) do
        enum_machine :state, %w[choice in_delivery], value_decorator: value_decorator
      end
    end

    it "decorates enum value for new record" do
      expect(model_with_decorator.new(state: "choice").state.am_i_choice?).to be(true)
      expect(model_with_decorator.new(state: "in_delivery").state.am_i_choice?).to be(false)
    end

    it "decorates enum value for existing record" do
      model_with_decorator.create(state: "choice")
      m = model_with_decorator.find_by(state: "choice")
      expect(m.state.am_i_choice?).to be(true)
    end

    it "forwards value_decorator when including EnumMachine[...] in ActiveRecord model" do
      value_decorator = decorator
      included_model =
        Class.new(TestModel) do
          include EnumMachine[state: { enum: %w[choice in_delivery], value_decorator: value_decorator }]
        end

      expect(included_model.new(state: "choice").state.am_i_choice?).to be(true)
      expect(included_model.new(state: "in_delivery").state.am_i_choice?).to be(false)
    end

    it "exposes record inside value_decorator" do
      m = model_with_decorator.new(state: "choice", color: "red")
      expect(m.state.label).to eq("choice red")
    end
  end

  describe("#enum_decorator") do
    let(:model) do
      Class.new(TestModel) do
        enum_machine :state, %w[choice in_delivery]
        include EnumMachine[color: { enum: %w[red green blue] }]
      end
    end

    let(:klass) do
      Class.new(TestModel) do
        enum_machine :state, %w[choice in_delivery]
        include EnumMachine[color: { enum: %w[red green blue] }]
      end
    end

    it "decorates plain class from ar" do
      decorating_model = model
      decorated_class =
        Class.new do
          include decorating_model::STATE.enum_decorator
          include decorating_model::COLOR.enum_decorator

          attr_accessor :state, :color
        end

      decorated_item = decorated_class.new
      decorated_item.state = "choice"
      decorated_item.color = "red"

      expect(decorated_item.state).to be_choice
      expect(decorated_item.color).to be_red
      expect(decorated_class::STATE::CHOICE).to eq "choice"
      expect(decorated_class::COLOR::RED).to eq "red"
    end

    it "decorates ar from plain class" do
      decorating_class = klass
      decorated_model =
        Class.new(TestModel) do
          include decorating_class::STATE.enum_decorator
          include decorating_class::COLOR.enum_decorator
        end

      decorated_item = decorated_model.new(state: "choice", color: "red")

      expect(decorated_item.state).to be_choice
      expect(decorated_item.color).to be_red
      expect(decorated_model::STATE::CHOICE).to eq "choice"
      expect(decorated_model::COLOR::RED).to eq "red"
    end

    it "decorates ar from ar" do
      decorating_model = model
      decorated_model =
        Class.new(TestModel) do
          include decorating_model::STATE.enum_decorator
          include decorating_model::COLOR.enum_decorator
        end

      decorated_item = decorated_model.new(state: "choice", color: "red")

      expect(decorated_item.state).to be_choice
      expect(decorated_item.color).to be_red
      expect(decorated_model::STATE::CHOICE).to eq "choice"
      expect(decorated_model::COLOR::RED).to eq "red"
    end
  end

  it "serialize model" do
    Object.const_set(:TestModelSerialize, model)
    m = TestModelSerialize.create(state: "choice", color: "wrong")

    unserialized_m = Marshal.load(Marshal.dump(m))

    expect(unserialized_m.state).to be_choice
    expect(unserialized_m.class::STATE::CHOICE).to eq("choice")
    expect(unserialized_m.color).to eq("wrong")
    expect(unserialized_m.color.red?).to be(false)
  end

  it "keeps cached enum value frozen after Marshal.load" do
    stub_const("TestModelSerializeCached", model)
    m = TestModelSerializeCached.create(state: "choice")
    m.state # init cached enum value

    unserialized_m = Marshal.load(Marshal.dump(m))

    expect(unserialized_m.state).to be_frozen
    expect(unserialized_m.state.record).to equal(unserialized_m)
  end

  it "serialize value" do
    Object.const_set(:TestModelSerialize, model)
    value = TestModelSerialize::STATE["choice"]
    value_after_serialize = Marshal.load(Marshal.dump(value))

    expect(value_after_serialize).to eq(value)
    expect(value_after_serialize.choice?).to be(true)
    expect(value_after_serialize).to be_frozen
  end

  it "keeps bound enum value frozen and preserves record after Marshal.load" do
    stub_const("TestModelSerializeValue", model)
    m = TestModelSerializeValue.create(state: "choice")
    value_after_serialize = Marshal.load(Marshal.dump(m.state))

    expect(value_after_serialize).to eq("choice")
    expect(value_after_serialize).to be_frozen
    expect(value_after_serialize.record).to eq(m)
  end

  it "returns state value by []" do
    expect(model::STATE["in_delivery"]).to eq "in_delivery"
    expect(model::STATE["in_delivery"].in_delivery?).to be(true)
    expect(model::STATE["in_delivery"].choice?).to be(false)
    expect(model::STATE["wrong"]).to be_nil
  end
end
