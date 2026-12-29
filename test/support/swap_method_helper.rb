# Replaces a method on one object for the length of a block and puts the original back, so a test can
# force an error branch without a mocking library. The implementation is a callable.
module SwapMethodHelper
  def swap_method(target, name, implementation)
    singleton = target.singleton_class
    # The method defined on the target itself. target.method(name) may return a wrapper from a prepended
    # module, as Bootsnap adds to YAML.load_file. Putting the wrapper back would leave it calling nothing.
    original = target.method(name)
    original = original.super_method until original.nil? || original.owner == singleton

    begin
      singleton.send(:define_method, name) { |*args, **kwargs, &blk| implementation.call(*args, **kwargs, &blk) }
      yield
    ensure
      original ? singleton.send(:define_method, name, original) : singleton.send(:remove_method, name)
    end
  end
end
