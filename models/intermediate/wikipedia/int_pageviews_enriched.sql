with pageviews as (

    select * from {{ ref('stg_wikipedia_pageviews') }}

),

enriched as (

    select
        occurrence_at,
        wiki_code,
        ends_with(wiki_code, '.m') as is_mobile,
        case
            when ends_with(wiki_code, '.m') then substr(wiki_code, 1, length(wiki_code) - 2)
            else wiki_code
        end as base_wiki_code,
        page_title,
        view_count

    from pageviews

)

select * from enriched
