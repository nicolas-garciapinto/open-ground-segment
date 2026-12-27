{#
  Test genérico: falla con cada fila donde la expresión NO se cumple.
  Uso en un .yml:
    data_tests:
      - expression_is_true:
          arguments:
            expression: "published_at_utc >= epoch_utc"
#}
{% test expression_is_true(model, expression) %}
select *
from {{ model }}
where not ({{ expression }})
{% endtest %}
