xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0" do
  xml.channel do
    xml.title @feed_title || "iReCALL - Latest Piles"
    xml.description @feed_description || "Latest piles from iReCALL learning platform"
    xml.link feeds_url
    xml.language "en"
    last_change = @piles.map(&:updated_at).max
    xml.lastBuildDate last_change.rfc822 if last_change

    @piles.each do |pile|
      xml.item do
        xml.title pile.name
        xml.description pile.description || "No description"
        xml.link category_pile_url(pile.category, pile)
        xml.guid category_pile_url(pile.category, pile), isPermaLink: true
        xml.pubDate pile.created_at.rfc822
        xml.author pile.user.display_name
        xml.category pile.category.name
      end
    end
  end
end
