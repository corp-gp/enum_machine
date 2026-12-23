# frozen_string_literal: true

class TestClass
  attr_accessor :state

  def initialize(state)
    @state = state
  end

  include EnumMachine[state: { enum: %w[choice in_delivery lost] }]
end

module ValueDecorator
  def am_i_choice?
    self == "choice"
  end

  def label
    "#{self} #{record.name}"
  end
end

class TestClassWithDecorator
  attr_accessor :state, :name

  def initialize(state, name = nil)
    @state = state
    @name = name
  end

  include EnumMachine[state: { enum: %w[choice in_delivery lost], value_decorator: ValueDecorator }]
end

RSpec.describe "DriverSimpleClass" do
  subject(:item) { TestClass.new("choice") }

  it { expect(item.state.choice?).to be true }
  it { expect(item.state.in_delivery?).to be false }
  it { expect(item.state.choice__in_delivery?).to be true }
  it { expect(item.state.lost__in_delivery?).to be false }
  it { expect { item.state.last__in_delivery? }.to raise_error(NoMethodError) }
  it { expect(item.state).to eq "choice" }
  it { expect(item.state.frozen?).to be true }
  it { expect(TestClass::STATE::IN_DELIVERY.in_delivery?).to be true }
  it { expect(TestClass::STATE::IN_DELIVERY.choice?).to be false }
  it { expect(TestClass::STATE::IN_DELIVERY.frozen?).to be true }

  describe "module" do
    it "returns state string" do
      expect(TestClass::STATE::IN_DELIVERY).to eq "in_delivery"
      expect(TestClass::STATE::IN_DELIVERY).to be_frozen
    end

    it "returns state array" do
      expect(TestClass::STATE::CHOICE__IN_DELIVERY).to eq %w[choice in_delivery]
      expect(TestClass::STATE::CHOICE__IN_DELIVERY).to be_frozen
    end

    it "raise exceptions unexists state" do
      expect { TestClass::STATE::CHOICE__CANCELLED }.to raise_error(NameError, "uninitialized constant TestClass::STATE::CANCELLED")
    end

    it "pretty print errors" do
      expect { item.state.human_name }.to raise_error(NoMethodError, /undefined method/)
    end

    context "when state is changed" do
      it "returns changed state string" do
        item.state = "choice"
        state_was = item.state

        item.state = "in_delivery"

        expect(item.state).to eq "in_delivery"
        expect(state_was).to eq "choice"
      end
    end
  end

  describe "TestClass::STATE const" do
    it "#values" do
      expect(TestClass::STATE.values).to eq(%w[choice in_delivery lost])
    end

    it "#[]" do
      expect(TestClass::STATE["in_delivery"]).to eq "in_delivery"
      expect(TestClass::STATE["in_delivery"].in_delivery?).to be(true)
      expect(TestClass::STATE["in_delivery"].choice?).to be(false)
      expect(TestClass::STATE["in_delivery"].in_delivery__choice?).to be(true)
      expect(TestClass::STATE["in_delivery"].lost__choice?).to be(false)
      expect(TestClass::STATE["wrong"]).to be_nil
    end

    it "#enum_decorator" do
      decorated_klass =
        Class.new do
          include TestClassWithDecorator::STATE.enum_decorator

          attr_accessor :state
        end

      decorated_item = decorated_klass.new
      decorated_item.state = "choice"

      expect(decorated_item.state).to be_choice
      expect(decorated_klass::STATE::CHOICE).to eq "choice"
    end
  end

  context "when definition order is changed" do
    let(:invert_definition_class) do
      Class.new do
        include EnumMachine[state: { enum: %w[choice in_delivery] }]

        attr_accessor :state
      end
    end

    it "nothing raised" do
      expect { invert_definition_class }.not_to raise_error

      item = invert_definition_class.new
      item.state = "choice"

      expect(item.state).to be_choice
    end
  end

  context "when with decorator" do
    it "decorates enum values" do
      expect(TestClassWithDecorator.new("choice").state.am_i_choice?).to be(true)
      expect(TestClassWithDecorator.new("in_delivery").state.am_i_choice?).to be(false)
    end

    it "decorates enum values in enum const" do
      expect(TestClassWithDecorator::STATE.values.map(&:am_i_choice?)).to eq([true, false, false])
      expect((TestClassWithDecorator::STATE.values & ["in_delivery"]).map(&:am_i_choice?)).to eq([false])
    end

    it "keeps decorating on serialization" do
      m = TestClassWithDecorator.new("choice")
      unserialized_m = Marshal.load(Marshal.dump(m))
      expect(unserialized_m.state.am_i_choice?).to be(true)
    end

    it "keeps decorating on #enum_decorator" do
      decorated_klass =
        Class.new do
          include TestClassWithDecorator::STATE.enum_decorator

          attr_accessor :state
        end

      decorated_item = decorated_klass.new
      decorated_item.state = "choice"

      expect(decorated_item.state.am_i_choice?).to be(true)
    end

    it "exposes record inside value_decorator" do
      obj = TestClassWithDecorator.new("choice", "order")
      expect(obj.state.label).to eq("choice order")

      obj_dup = obj.dup
      obj_dup.name = "copy"
      expect(obj_dup.state.label).to eq("choice copy")
      expect(obj.state.label).to eq("choice order")

      obj_clone = obj.clone
      obj_clone.name = "cloned"
      expect(obj_clone.state.label).to eq("choice cloned")
      expect(obj.state.label).to eq("choice order")
    end
  end

  it "serialize class" do
    m = TestClass.new("choice")

    unserialized_m = Marshal.load(Marshal.dump(m))

    expect(unserialized_m.state).to be_choice
    expect(unserialized_m.class::STATE::CHOICE).to eq "choice"
  end

  it "serialize value" do
    value = TestClass::STATE["choice"]
    value_after_serialize = Marshal.load(Marshal.dump(value))

    expect(value_after_serialize).to eq(value)
    expect(value_after_serialize.choice?).to be(true)
    expect(value_after_serialize).to be_frozen
  end
end
