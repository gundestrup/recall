# frozen_string_literal: true

class SearchController < ApplicationController
  def index
    load_search_results
  end
end
