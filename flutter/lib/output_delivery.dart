// A PDF and editable document are two representations of one billable output.
Map<String, dynamic> outputDelivery({
  String templateId = 'dietograms-booklet-v1',
}) => {
  'formats': ['pdf', 'editable-document'],
  'destination': 'diet-plan-editor',
  'creditPolicy': 'one-credit-per-completed-output-v1',
  'templateId': templateId,
  'representationsPerOutput': 2,
};
