xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0" do
  xml.channel do
    xml.title t("info.index.rss_title")
    xml.description t("info.index.rss_description")
    xml.link feeds_url

    Array(@latest_piles).each do |pile|
      xml.item do
        xml.title pile.name
        xml.description pile.description.to_s
        xml.link category_pile_url(pile.category, pile)
        xml.guid category_pile_url(pile.category, pile)
        xml.pubDate pile.created_at.rfc822
      end
    end
  end
end
