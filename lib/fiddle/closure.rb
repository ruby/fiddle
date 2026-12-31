# frozen_string_literal: true
module Fiddle
  class Closure
    class << self
      # Create a new closure. If a block is given, the created closure
      # is automatically freed after the given block is executed.
      #
      # The all given arguments are passed to Fiddle::Closure.new. So
      # using this method without block equals to Fiddle::Closure.new.
      #
      # == Example
      #
      #   Fiddle::Closure.create(TYPE_INT, [TYPE_INT]) do |closure|
      #     # closure is freed automatically when this block is finished.
      #   end
      def create(*args)
        if block_given?
          closure = new(*args)
          begin
            yield(closure)
          ensure
            closure.free
          end
        else
          new(*args)
        end
      end
    end

    # the C type of the return of the FFI closure
    attr_reader :ctype

    # arguments of the FFI closure
    attr_reader :args

    # Extends Fiddle::Closure to allow for building the closure in a block
    class BlockCaller < Fiddle::Closure

      # == Description
      #
      # Construct a new BlockCaller object.
      #
      # * +ctype+ is the C type to be returned
      # * +args+ are passed the callback
      # * +abi+ is the application binary interface (ABI), which specifies the
      #   calling convention used by the C code calling the closure. It defaults
      #   to Fiddle::Function::DEFAULT, the platform's default ABI. If the caller
      #   uses a different convention, specify the matching ABI.
      #
      # If there is an error in preparing the +ffi_cif+ or +ffi_prep_closure+,
      # then a RuntimeError will be raised.
      #
      # == Example
      #
      #   include Fiddle
      #
      #   cb = Closure::BlockCaller.new(TYPE_INT, [TYPE_INT]) do |one|
      #     one
      #   end
      #
      #   func = Function.new(cb, [TYPE_INT], TYPE_INT)
      #
      # == Passing a Ruby method to C
      #
      # On systems where +qsort+ is available through Fiddle::Handle::DEFAULT,
      # a BlockCaller can act as the comparator for this C library function.
      # The comparator receives pointers to two elements and returns an int
      # which indicates their sort order.
      #
      #   require 'fiddle'
      #
      #   qsort = Fiddle::Function.new(
      #     Fiddle::Handle::DEFAULT['qsort'],
      #     [Fiddle::TYPE_VOIDP, Fiddle::TYPE_SIZE_T,
      #      Fiddle::TYPE_SIZE_T, Fiddle::TYPE_VOIDP],
      #     Fiddle::TYPE_VOID
      #   )
      #
      #   def compare_ints(left, right)
      #     left[0, Fiddle::SIZEOF_INT].unpack1('i!') <=>
      #       right[0, Fiddle::SIZEOF_INT].unpack1('i!')
      #   end
      #
      #   compare = Fiddle::Closure::BlockCaller.new(
      #     Fiddle::TYPE_INT, [Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP],
      #     &method(:compare_ints)
      #   )
      #
      #   numbers = [3, -1, 2, 2]
      #   bytes = numbers.pack('i!*')
      #   begin
      #     Fiddle::Pointer.malloc(bytes.bytesize, Fiddle::RUBY_FREE) do |data|
      #       data[0, bytes.bytesize] = bytes
      #       qsort.call(data, numbers.length, Fiddle::SIZEOF_INT, compare)
      #       p data[0, bytes.bytesize].unpack('i!*') #=> [-1, 2, 2, 3]
      #     end
      #   ensure
      #     compare.free
      #   end
      #
      # Keep the closure alive until the C code can no longer call it.
      # Since +qsort+ calls the comparator only during its execution, the
      # closure can be freed after +qsort+ returns. If another C API keeps
      # a callback for later use, keep a Ruby reference to its closure
      # and free it only when that API no longer uses it.
      #
      def initialize ctype, args, abi = Fiddle::Function::DEFAULT, &block
        super(ctype, args, abi)
        @block = block
      end

      # Calls the constructed BlockCaller, with +args+
      #
      # For an example see Fiddle::Closure::BlockCaller.new
      #
      def call *args
        @block.call(*args)
      end
    end
  end
end
