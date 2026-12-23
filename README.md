# Enum Machine

`Enum Machine` is a library for defining enums and setting state machines for attributes in ActiveRecord models and plain Ruby classes.

It has no runtime dependencies: Rails is not required. The ActiveRecord integration turns on automatically when ActiveRecord is loaded.

You can visualize transitions map with [enum_machine-contrib](https://github.com/corp-gp/enum_machine-contrib)

## Why is `enum_machine` better than [state_machines](https://github.com/state-machines/state_machines) / [aasm](https://github.com/aasm/aasm)?

- faster [5x](#Benchmarks)
- code lines: `enum_machine` - 348, `AASM` - 2139
- namespaced (via attr) by default: `order.state.to_collected`
- [aliases](#aliases)
- guarantees of existing transitions
- simple run transitions with callbacks `order.update(state: "collected")` or `order.state.to_collected`
- `aasm` / `state_machines` **event driven**, `enum_machine` **state driven**

```ruby
# aasm
event :complete do # complete/collected - dichotomy between states and events
  before { puts "event complete" }
  transitions from: :collecting, to: :collected
end

# pay/archived difficult to remember the relationship between statuses and events
# try to explain this to the logic of business stakeholders
event :pay do
  transitions from: [:created, :collected], to: :archived
end

order = Order.create(state: "collecting")
order.update(state: "archived") # not check transitions, invalid logic
order.update(state: "collected") # not run callbacks
order.complete # need use event for transition, but your object in UI and DB have only states

# enum_machine
transitions( # simple readable transitions map
  "collecting" => "collected",
  "collected"  => "archived",
)
before_transition("collecting" => "collected") { puts "event complete" }

order = Order.create(state: "collecting")
order.update(state: "archived") # checked transitions, raise exception
order.update(state: "collected") # run callbacks
```

## Installation

Add to your Gemfile:

```ruby
gem "enum_machine"
```

## Usage

### Enums

```ruby
# With ActiveRecord
class Product < ActiveRecord::Base
  enum_machine :color, %w[red green yellow]
end

# Or with plain class
class Product
  # attributes must be defined before including the EnumMachine module
  attr_accessor :color

  include EnumMachine[color: { enum: %w[red green yellow] }]
  # or reuse from model
  Product::COLOR.enum_decorator
end

Product::COLOR.values # => ["red", "green", "yellow"]
Product::COLOR::RED # => "red"
Product::COLOR::RED.red? # => true
Product::COLOR::RED.human_name # => "Красный"
Product::COLOR::RED__GREEN # => ["red", "green"]

Product::COLOR["red"].red? # => true
Product::COLOR["red"].human_name # => "Красный"

product = Product.new
product.color # => nil
product.color = "red"
product.color.red? # => true
product.color.red__yellow? # => true
product.color.green__yellow? # => false
product.color.human_name # => "Красный"
```

### Aliases

```ruby
class Product < ActiveRecord::Base
  enum_machine :state, %w[created approved published] do
    aliases(
      "forming" => %w[created approved],
    )
  end
end

Product::STATE.forming # => %w[created approved]

product = Product.new(state: "created")
product.state.forming? # => true
```

### Value decorator

You can extend value object with decorator. Inside decorator methods, the `owner` method returns the owner object (ActiveRecord model, plain Ruby class, or a class with `enum_decorator`).

```ruby
# Value classes nested from base class
module ColorDecorator
  def hex
    case self
    when Product::COLOR::RED then "#ff0000"
    when Product::COLOR::GREEN then "#00ff00"
    end
  end

  def label
    "#{self} #{owner.name}"
  end
end

class Product
  attr_accessor :name, :color

  include EnumMachine[color: {
    enum:            %w[red green],
    value_decorator: ColorDecorator
  }]
end

product = Product.new
product.name = "apple"
product.color = "red"
product.color.hex # => "#ff0000"
product.color.label # => "red apple"
```

### Transitions

```ruby
class Product < ActiveRecord::Base
  enum_machine :color, %w[red green blue]
  enum_machine :state, %w[created approved cancelled activated] do
    # transitions(any => any) - allow all transitions
    transitions(
      nil                    => "created",
      "created"              => [nil, "approved"],
      %w[cancelled approved] => "activated",
      "activated"            => %w[created cancelled],
    )

    # Will be executed in `before_save` callback
    before_transition "created" => "approved" do |product|
      product.color = "green" if product.color.red?
    end

    # Will be executed in `after_save` callback
    after_transition %w[created] => %w[approved] do |product|
      product.color = "red"
    end

    after_transition any => "cancelled" do |product|
      product.cancelled_at = Time.zone.now
    end
  end
end

product = Product.create(state: "created")
product.state.possible_transitions # => [nil, "approved"]
product.state.can_activated? # => false
product.state.to_activated! # => EnumMachine::Error: transition "created" => "activated" not defined in enum_machine
product.state.to_approved! # => true; equal to `product.update!(state: "approved")`
```

#### Skip transitions
```ruby
product = Product.new(state: "created")
product.skip_state_transitions { product.save }
```

method generated as `skip_#{enum_name}_transitions`

#### Skip in factories
```ruby
FactoryBot.define do
  factory :product do
    name { Faker::Commerce.product_name }
    to_create { |product| product.skip_state_transitions { product.save! } }
  end
end
```

### I18n

Translations use the [i18n](https://github.com/ruby-i18n/i18n) gem. It comes with Rails; without Rails, add `gem "i18n"` to your Gemfile and `require "i18n"` before using `i18n_scope`.

**ru.yml**
```yml
ru:
  enums:
    product:
      color:
        red: Красный
        green: Зеленый
```

```ruby
# ActiveRecord
class Product < ActiveRecord::Base
  enum_machine :color, %w[red green]
end

# Plain class
class Product
  # attributes must be defined before including the EnumMachine module
  attr_accessor :color
  # `i18n_scope` option must be explicitly set to use methods below
  include EnumMachine[color: { enum: %w[red green], i18n_scope: "product" }]
end

Product::COLOR.human_name_for("red") # => "Красный"
Product::COLOR.values_for_form # => [["Красный", "red"], ["Зеленый", "green"]]

product = Product.new(color: "red")
product.color.human_name # => "Красный"
```

I18n scope can be changed with `i18n_scope` option:

```ruby
# For ActiveRecord
class Product < ActiveRecord::Base
  enum_machine :color, %w[red green], i18n_scope: "users.product"
end

# For plain class
class Product
  include EnumMachine[color: { enum: %w[red green], i18n_scope: "users.product" }]
end
```

### Standalone enum

`EnumMachine.enum` builds an enum class without a host attribute: for computed values,
virtual attributes, permissions, or constants shared across classes.

It provides constants, `values`, lookup `[]`, predicates (including combined `foo__bar?`),
I18n, and custom decorators:

```ruby
module ReviewTypeDecorator
  def bonus_value
    case self
    when Comment::REVIEW_TYPE::VIDEO then 100
    when Comment::REVIEW_TYPE::PHOTO then 50
    else 10
    end
  end
end

class Comment < ActiveRecord::Base
  REVIEW_TYPE = EnumMachine.enum(
    %w[text photo video],
    i18n_scope: "comment.review_type",
    value_decorator: ReviewTypeDecorator,
  )

  # computed, not a database column
  def review_type
    if video_ids.any?
      REVIEW_TYPE::VIDEO
    elsif photo_ids.any?
      REVIEW_TYPE::PHOTO
    else
      REVIEW_TYPE::TEXT
    end
  end
end

# Constants and listing
Comment::REVIEW_TYPE.values                 # => ["text", "photo", "video"]
Comment::REVIEW_TYPE::VIDEO                 # => "video"
Comment::REVIEW_TYPE::PHOTO__VIDEO          # => ["photo", "video"]

# Lookup by string or symbol
Comment::REVIEW_TYPE["video"]               # => "video"
Comment::REVIEW_TYPE[:video]                # => "video"
Comment::REVIEW_TYPE["unknown"]             # => nil

# Decorator methods
Comment::REVIEW_TYPE::VIDEO.bonus_value     # => 100

# Predicates on computed values
comment = Comment.new(video_ids: [1])
comment.review_type.video?                  # => true
comment.review_type.photo__video?           # => true
comment.review_type.bonus_value             # => 100

# Form helpers (when i18n_scope is set)
Comment::REVIEW_TYPE.values_for_form
# => [["Text", "text"], ["Photo", "photo"], ["Video", "video"]]

# Reuse with enum_decorator in other classes or models
class UserFeedback < ActiveRecord::Base
  # requires `review_type` database column (or `attr_accessor :review_type` in plain classes)
  include Comment::REVIEW_TYPE.enum_decorator
end
```

In `ActiveRecord` models, `enum_machine :attribute` relies on a database column for persistence
and dirty tracking. `EnumMachine.enum` is designed for everything else where you still want
enum capabilities without an underlying column, and can be plugged into classes via `.enum_decorator`.

### dry-types

Optional integration with [dry-types](https://dry-rb.org/gems/dry-types) (add `dry-types` to your Gemfile,
it is loaded on first use). The type coerces a string to the enum value and rejects everything else.

```ruby
class ProductForm < Dry::Struct
  attribute :color, Product::COLOR.dry_type
end

form = ProductForm.new(color: "red")
form.color.red? # => true
form.color.human_name # => "Красный"

ProductForm.new(color: "blue") # => Dry::Struct::Error

# Limit allowed values
Product::COLOR.dry_type(only: %w[red green])
Product::COLOR.dry_type(except: "yellow")

# nil is rejected by default, use dry-types `optional` to allow it
Product::COLOR.dry_type.optional
```

## Benchmarks
[test/performance.rb](../master/test/performance.rb) (Ruby 4.0.10, ActiveRecord 8.1.4.1, `aasm` 6.0.0, `state_machines` 0.306.0, `state_machines-activerecord` 0.305.0)

### ActiveRecord

| Gem            | Method                                                            |                                 |
| :---           |                                                              ---: | :---                            |
| enum_machine   | order.state.forming?                                              |  4863220.0 i/s                  |
| state_machines | order.forming?                                                    |   879099.8 i/s - 5.53x  slower  |
| aasm           | order.forming?                                                    |   543424.9 i/s - 8.95x  slower  |
|                |                                                                   |                                 |
| enum_machine   | order.state.can_closed?                                           |  2728621.4 i/s                  |
| aasm           | order.may_to_closed?                                              |   107894.0 i/s - 25.29x  slower |
| state_machines | order.can_to_closed?                                              |     4199.8 i/s - 649.71x slower |
|                |                                                                   |                                 |
| enum_machine   | Order::STATE.values                                               | 27336502.6 i/s                  |
| aasm           | Order.aasm(:state).states.map(&:name)                             |   502616.1 i/s - 54.39x  slower |
| state_machines | Order.state_machines[:state].states.map(&:value)                  |   496562.2 i/s - 55.05x  slower |
|                |                                                                   |                                 |
| enum_machine   | order.state = "forming" and order.valid?                          |   112846.3 i/s                  |
| state_machines | order.state_event = "to_forming" and order.valid?                 |    13018.9 i/s - 8.67x  slower  |
| aasm           | order.to_forming                                                  |    10872.2 i/s - 10.38x  slower |

### Plain Ruby class (PORO, without state machine)

| Gem            | Method                                                            |                                 |
| :---           |                                                              ---: | :---                            |
| enum_machine   | order.state.forming?                                              |  9432908.9 i/s                  |
| state_machines | order.forming?                                                    |  1136220.6 i/s - 8.30x  slower  |
| aasm           | order.forming?                                                    |   823429.4 i/s - 11.46x  slower |
|                |                                                                   |                                 |
| enum_machine   | Order::STATE.values                                               | 26715501.9 i/s                  |
| aasm           | Order.aasm(:state).states.map(&:name)                             |   566586.2 i/s - 47.15x  slower |
| state_machines | Order.state_machines[:state].states.map(&:value)                  |   483777.6 i/s - 55.22x  slower |


## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
