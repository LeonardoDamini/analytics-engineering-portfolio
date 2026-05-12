with payments as (

    select * from {{ ref('stg_stripe__payments') }}

),

orders as (

    select * from {{ ref('stg_jaffle_shop__orders') }}

),

final as (

    select
        payments.payment_id,
        payments.order_id,
        orders.customer_id,
        payments.payment_method,
        payments.payment_status,
        payments.payment_status = 'success' as is_successful,
        payments.payment_amount,
        payments.payment_created,
        cast(payments.payment_created as date) as payment_date

    from payments

    left join orders using (order_id)

)

select * from final
