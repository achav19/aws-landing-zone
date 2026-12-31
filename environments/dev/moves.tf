moved {
  from = aws_subnet.private["az1"]
  to   = aws_subnet.adam_lab_subnet1
}

moved {
  from = aws_subnet.private["az2"]
  to   = aws_subnet.adam_lab_subnet2
}