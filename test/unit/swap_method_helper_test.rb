require "test_helper"

class SwapMethodHelperTest < ActiveSupport::TestCase
  test "a method wrapped by a prepended module works again afterwards" do
    target = Class.new { def self.greet = "hello" }
    target.singleton_class.prepend(Module.new { def greet = "#{super}!" })

    swap_method(target, :greet, -> { "swapped" }) { assert_equal "swapped!", target.greet }

    assert_equal "hello!", target.greet
  end

  test "an inherited method is inherited again afterwards" do
    parent = Class.new { def self.greet = "hello" }
    child = Class.new(parent)

    swap_method(child, :greet, -> { "swapped" }) { assert_equal "swapped", child.greet }

    assert_equal "hello", child.greet
    assert_not_includes child.singleton_methods(false), :greet
  end

  test "the original comes back when the block fails" do
    target = Class.new { def self.greet = "hello" }

    assert_raises(RuntimeError) { swap_method(target, :greet, -> { "swapped" }) { raise "stop" } }

    assert_equal "hello", target.greet
  end
end
