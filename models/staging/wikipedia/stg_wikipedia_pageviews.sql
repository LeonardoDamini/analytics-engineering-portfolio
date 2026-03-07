with source as (
    select * from {{ source('wikipedia', 'pageviews_2025') }}
    where datehour = timestamp('2025-01-01 00:00:00')
),

renamed as (
    select
        datehour as occurrence_at,
        wiki as wiki_code,
        title as page_title,
        views as view_count
    from source
)

select * from renamed