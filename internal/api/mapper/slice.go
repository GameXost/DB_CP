package mapper

func Slice[From, To any](values []From, convert func(From) To) []To {
	// пустой список отдаём как [], даже если пришёл nil
	result := make([]To, len(values))
	for j, value := range values {
		result[j] = convert(value)
	}
	return result
}
