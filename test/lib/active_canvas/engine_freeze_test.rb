require "test_helper"
require "open3"
require "rbconfig"

class ActiveCanvas::EngineFreezeTest < ActiveSupport::TestCase
  # Re-establish the post-boot frozen state in case another test class called
  # reset_for_testing! in its teardown before this class runs.
  setup { ActiveCanvas::DataSources.freeze! }

  test "registry is frozen after Rails boot" do
    # The dummy app has already booted; the registry should be frozen.
    assert ActiveCanvas::DataSources.frozen?, "registry should be frozen after host initializer"
  end

  test "later railties still initialize before the finisher and freeze" do
    application = Rails.root.join("config/application").to_s
    script = <<~RUBY
      ENV["RAILS_ENV"] = "test"
      require "bundler/setup"
      require "rails/all"
      require "active_canvas"

      class LaterEngine < Rails::Engine
        initializer "later_engine.touch_autoload_paths" do
          ActiveSupport::Dependencies.autoload_paths << File.expand_path("later-autoload", __dir__)
        end
      end

      require #{application.inspect}
      Rails.application.initialize!

      abort "data sources were not frozen" unless ActiveCanvas::DataSources.frozen?
      abort "host source was not registered" unless ActiveCanvas::DataSources.registered?(:latest_articles)
    RUBY
    stdout, stderr, status = Open3.capture3(
      { "RAILS_ENV" => "test" }, RbConfig.ruby, "-e", script, chdir: Rails.root.parent.parent.to_s
    )
    assert status.success?, "boot failed: #{stdout}\n#{stderr}"
  end
end
